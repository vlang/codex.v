module codex_utils_elapsed

import math.bits

// Translated from Rust 1.95.0 at 59807616e1fa2540724bfbac14d7976d7e4a3860:
// library/core/src/num/flt2dec/strategy/dragon.rs (exact/fixed mode and helpers),
// library/core/src/num/flt2dec/estimator.rs, and flt2dec::round_up.
// See LICENSE-RUST-MIT. The shortest mode and Grisu optimization are outside
// this dependency's scope; the original exact Dragon algorithm runs directly.
//
// Almost direct (but slightly optimized) Rust translation of Figure 3 of
// "Printing Floating-Point Numbers Quickly and Accurately": Burger, R. G.
// and Dybvig, R. K. 1996, SIGPLAN Not. 31, 5 (May 1996), 108–116.

const float_pow10 = [u32(1), 10, 100, 1_000, 10_000, 100_000, 1_000_000, 10_000_000, 100_000_000,
	1_000_000_000]
// Precalculated arrays of digits for 5^(2^n).
const float_pow5to16 = [u32(0x86f26fc1), 0x23]
const float_pow5to32 = [u32(0x85acef81), 0x2d6d415b, 0x4ee]
const float_pow5to64 = [u32(0xbf6a1f01), 0x6e38ed64, 0xdaa797ed, 0xe93ff9f4, 0x184f03]
const float_pow5to128 = [u32(0x2e953e01), 0x3df9909, 0xf1538fd, 0x2374e42f, 0xd3cff5ec, 0xc404dc08,
	0xbccdb0da, 0xa6337f19, 0xe91f2603, 0x24e]
const float_pow5to256 = [u32(0x982e7c01), 0xbed3875b, 0xd8d99f72, 0x12152f87, 0x6bde50c6, 0xcf4a6e70,
	0xd595d80f, 0x26b2716e, 0xadc666b0, 0x1d153624, 0x3c42d35a, 0x63ff540e, 0xcc5573c0, 0x65f9ef17,
	0x55bc28f2, 0x80dcc7f7, 0xf46eeddc, 0x5fdcefce, 0x553f7]

fn float_mul_pow10(mut x FloatBig32x40, n int) {
	assert n < 512
	// Save ourselves the left shift for the smallest cases.
	if n < 8 {
		x.mul_small(float_pow10[n & 7])
		return
	}
	// Multiply by the powers of 5 and shift the 2s in at the end.
	// This keeps the intermediate products smaller and faster.
	if n & 7 != 0 { x.mul_small(float_pow10[n & 7] >> (n & 7)) }
	if n & 8 != 0 { x.mul_small(float_pow10[8] >> 8) }
	if n & 16 != 0 { x.mul_digits(&float_pow5to16) }
	if n & 32 != 0 { x.mul_digits(&float_pow5to32) }
	if n & 64 != 0 { x.mul_digits(&float_pow5to64) }
	if n & 128 != 0 { x.mul_digits(&float_pow5to128) }
	if n & 256 != 0 { x.mul_digits(&float_pow5to256) }
	x.mul_pow2(n)
}

fn float_div_2pow10(mut x FloatBig32x40, exponent int) {
	mut n := exponent
	largest := float_pow10.len - 1
	for n > largest {
		x.div_rem_small(float_pow10[largest])
		n -= largest
	}
	x.div_rem_small(float_pow10[n] << 1)
}

// Finds k_0 such that 10^(k_0-1) < mant*2^exp <= 10^(k_0+1).
// This approximates k = ceil(log_10(mant*2^exp)); the true k is k_0 or k_0+1.
fn float_estimate_scaling_factor(mant u64, exp i16) i16 {
	// 2^(nbits-1) < mant <= 2^nbits if mant > 0.
	nbits := i64(64 - bits.leading_zeros_64(mant - 1))
	// 1292913986 = floor(2^32 * log_10 2), so this always underestimates
	// (or is exact), but not much.
	return i16(((nbits + i64(exp)) * 1_292_913_986) >> 32)
}

// When d contains decimal digits, increase the last digit and propagate carry.
// Returns a next digit when this causes the length to change. The explicit len
// maps the borrowed initialized prefix of the fixed buffer without allocating.
fn float_round_up(mut d [1024]u8, len int) ?u8 {
	for i := len - 1; i >= 0; i-- {
		if d[i] != `9` {
			// d[i+1..n] is all nines.
			d[i]++
			for j in i + 1 .. len { d[j] = `0` }
			return none
		}
	}
	if len == 0 {
		// An empty buffer rounds up (a bit strange but reasonable).
		return `1`
	}
	// 999..999 rounds to 1000..000 with an increased exponent.
	d[0] = `1`
	for i in 1 .. len { d[i] = `0` }
	return `0`
}

// The exact and fixed mode implementation for Dragon. A returned initialized
// prefix length maps the Rust borrowed &[u8] result; the caller retains buf.
fn float_format_exact(d &FloatDecoded, mut buf [1024]u8, capacity int, limit i16) (int, i16) {
	assert capacity >= 0 && capacity <= buf.len
	assert d.mant > 0
	assert d.minus > 0
	assert d.plus > 0
	assert d.mant <= ~u64(0) - d.plus
	assert d.mant >= d.minus

	// Estimate k_0 from original inputs satisfying 10^(k_0-1) < v <= 10^(k_0+1).
	mut k := float_estimate_scaling_factor(d.mant, d.exp)

	// v = mant / scale.
	mut mant := FloatBig32x40.from_u64(d.mant)
	mut scale := FloatBig32x40.from_small(1)
	if d.exp < 0 { scale.mul_pow2(-int(d.exp)) } else { mant.mul_pow2(int(d.exp)) }

	// Divide mant by 10^k. Now scale / 10 < mant <= scale * 10.
	if k >= 0 { float_mul_pow10(mut scale, int(k)) } else { float_mul_pow10(mut mant, -int(k)) }

	// Fixup when mant + plus >= scale, where plus / scale = 10^-buf.len() / 2.
	// To keep the fixed-size bignum, use mant + floor(plus) >= scale.
	// We do not modify scale, since we can skip the initial multiplication instead.
	// As with the shortest algorithm, d[0] can be zero but will be rounded up.
	mut fixup := scale.clone()
	float_div_2pow10(mut fixup, capacity)
	fixup.add(&mant)
	if fixup.cmp(&scale) >= 0 {
		// Equivalent to scaling scale by 10.
		k++
	} else {
		mant.mul_small(10)
	}

	// With the last-digit limitation, shorten the buffer before rendering to
	// avoid double rounding. We must enlarge it again if rounding up occurs!
	mut len := if k < limit {
		// We cannot even produce one digit, e.g. 9.5 being rounded to 10.
		// Return an empty buffer, except the later rounding-up case at k == limit
		// must produce exactly one digit.
		0
	} else if int(k) - int(limit) < capacity {
		int(k) - int(limit)
	} else {
		capacity
	}

	if len > 0 {
		// Cache (2, 4, 8) * scale for digit generation. This is expensive, so
		// do not calculate them when the buffer is empty.
		mut scale2 := scale.clone()
		scale2.mul_pow2(1)
		mut scale4 := scale.clone()
		scale4.mul_pow2(2)
		mut scale8 := scale.clone()
		scale8.mul_pow2(3)

		for i in 0 .. len {
			if mant.is_zero() {
				// Following digits are all zeroes. Stop here; do not perform
				// rounding, but fill the remaining digits.
				for j in i .. len { buf[j] = `0` }
				// The returned prefix is fully initialized.
				return len, k
			}

			mut digit := u8(0)
			if mant.cmp(&scale8) >= 0 {
				mant.sub(&scale8)
				digit += 8
			}
			if mant.cmp(&scale4) >= 0 {
				mant.sub(&scale4)
				digit += 4
			}
			if mant.cmp(&scale2) >= 0 {
				mant.sub(&scale2)
				digit += 2
			}
			if mant.cmp(&scale) >= 0 {
				mant.sub(&scale)
				digit++
			}
			assert mant.cmp(&scale) < 0
			assert digit < 10
			buf[i] = `0` + digit
			mant.mul_small(10)
		}
	}

	// Round up if we stop in the middle of digits. If following digits are
	// exactly 5000..., inspect the prior digit and round to even (do not
	// round up when that prior digit is even).
	scale.mul_small(5)
	order := mant.cmp(&scale)
	if order > 0 || (order == 0 && len > 0 && buf[len - 1] & 1 == 1) {
		// If rounding up changes the length, change the exponent. A fixed
		// number of digits was requested, so do not alter the buffer...
		// The prefix passed to round_up is fully initialized.
		if c := float_round_up(mut buf, len) {
			// ...unless fixed precision was requested. If the original
			// buffer was empty, add a digit only when k == limit (edge case).
			k++
			if k > limit && len < capacity {
				buf[len] = c
				len++
			}
		}
	}
	// The returned prefix is fully initialized.
	return len, k
}
