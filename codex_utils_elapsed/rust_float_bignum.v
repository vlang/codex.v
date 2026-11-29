module codex_utils_elapsed

import math.bits

// Translated dependency operations from Rust 1.95.0,
// library/core/src/num/bignum.rs at 59807616e1fa2540724bfbac14d7976d7e4a3860.
// The Rust MIT license is included in LICENSE-RUST-MIT.
//
// Custom arbitrary-precision number (bignum) implementation.
// This is designed to avoid heap allocation at the expense of stack memory.
// Big32x40 is limited by 32 × 40 = 1,280 bits and uses 160 bytes for digits.
// This is more than enough for round-tripping all possible finite f64 values.
// Each bignum still tracks the actual digit usage.
//
// Only the operations used by the exact/fixed formatter and its source tests
// are translated. Mutable-reference return values are expressed as consecutive
// mut calls, retaining the same owner. No mutable method copies the bignum.

// Stack-allocated arbitrary-precision (up to a certain limit) integer.
// This is backed by a fixed-size array of "digits". Copying this array
// recklessly may hurt performance, so Rust makes it explicitly Clone, not Copy.
// All operations panic on overflow; callers must use a large enough bignum.
struct FloatBig32x40 {
mut:
	// One plus the offset to the maximum digit in use. This does not decrease;
	// base[size..] must remain zero, so computation order matters.
	size int
	// [a, b, c, ...] represents a + b*2^32 + c*2^64 + ...
	base [40]u32
}

// V has no borrowed fixed-array slice value. This allocation-free view maps
// Rust's &[u32] while keeping ownership in the fixed array or constant array.
struct FloatDigits {
	data &u32
	len  int
}

// Makes a bignum from one digit.
fn FloatBig32x40.from_small(value u32) FloatBig32x40 {
	mut base := [40]u32{}
	base[0] = value
	return FloatBig32x40{ size: 1, base: base }
}

// Makes a bignum from a u64 value.
fn FloatBig32x40.from_u64(value u64) FloatBig32x40 {
	mut v := value
	mut base := [40]u32{}
	mut size := 0
	for v > 0 {
		base[size] = u32(v)
		v >>= 32
		size++
	}
	return FloatBig32x40{ size: size, base: base }
}

// Returns the internal digits as a borrowed slice [a, b, c, ...] whose
// numeric value is a + b*2^32 + c*2^64 + ...
fn (value &FloatBig32x40) digits() FloatDigits {
	return FloatDigits{ data: unsafe { &value.base[0] }, len: value.size }
}

// Returns true if the bignum is zero.
fn (value &FloatBig32x40) is_zero() bool {
	for digit in value.base[..value.size] {
		if digit != 0 { return false }
	}
	return true
}

// Returns the number of bits necessary to represent this value. Zero needs 0 bits.
fn (value &FloatBig32x40) bit_length() int {
	// Find the most significant non-zero digit.
	for i := value.size - 1; i >= 0; i-- {
		if value.base[i] != 0 {
			return i * 32 + 32 - bits.leading_zeros_32(value.base[i])
		}
	}
	// There are no non-zero digits, i.e., the number is zero.
	return 0
}

// Adds other to itself, preserving Rust's mutable-reference receiver.
fn (mut value FloatBig32x40) add(other &FloatBig32x40) {
	mut size := if value.size > other.size { value.size } else { other.size }
	mut carry := false
	for i in 0 .. size {
		// u32::carrying_add: the u64 temporary retains the carry bit.
		sum := u64(value.base[i]) + u64(other.base[i]) + u64(carry)
		value.base[i] = u32(sum)
		carry = sum >> 32 != 0
	}
	if carry {
		value.base[size] = 1
		size++
	}
	value.size = size
}

// Subtracts other from itself, preserving Rust's mutable-reference receiver.
fn (mut value FloatBig32x40) sub(other &FloatBig32x40) {
	size := if value.size > other.size { value.size } else { other.size }
	mut no_borrow := true
	for i in 0 .. size {
		sum := u64(value.base[i]) + u64(~other.base[i]) + u64(no_borrow)
		value.base[i] = u32(sum)
		no_borrow = sum >> 32 != 0
	}
	assert no_borrow
	value.size = size
}

// Multiplies itself by a digit-sized other.
fn (mut value FloatBig32x40) mul_small(other u32) {
	mut size := value.size
	mut carry := u32(0)
	for i in 0 .. size {
		// u32::carrying_mul, without losing the high digit.
		product := u64(value.base[i]) * u64(other) + u64(carry)
		value.base[i] = u32(product)
		carry = u32(product >> 32)
	}
	if carry > 0 {
		value.base[size] = carry
		size++
	}
	value.size = size
}

// Multiplies itself by 2^bits.
fn (mut value FloatBig32x40) mul_pow2(shift int) {
	digits := shift / 32
	shift_bits := shift % 32
	assert digits < 40
	for i in 40 - digits .. 40 {
		assert value.base[i] == 0
	}
	assert shift_bits == 0 || value.base[40 - digits - 1] >> (32 - shift_bits) == 0

	// Shift by digits * 32 bits.
	for i := value.size - 1; i >= 0; i-- {
		value.base[i + digits] = value.base[i]
	}
	for i in 0 .. digits { value.base[i] = 0 }

	// Shift by the remaining bits.
	mut size := value.size + digits
	if shift_bits > 0 {
		last := size
		overflow := value.base[last - 1] >> (32 - shift_bits)
		if overflow > 0 {
			value.base[last] = overflow
			size++
		}
		for i := last - 1; i >= digits + 1; i-- {
			value.base[i] = (value.base[i] << shift_bits) | (value.base[i - 1] >> (32 - shift_bits))
		}
		value.base[digits] <<= shift_bits
		// base[..digits] is zero, so there is no need to shift it.
	}
	value.size = size
}

// Multiplies itself by other[0] + other[1]*2^32 + other[2]*2^64 + ...
fn (mut value FloatBig32x40) mul_digits(other &[]u32) {
	// The internal routine works best when aa.len <= bb.len.
	mut result := [40]u32{}
	left := value.digits()
	right := FloatDigits{ data: unsafe { other.data }, len: other.len }
	size := if value.size < other.len {
		float_mul_inner(mut result, left, right)
	} else {
		float_mul_inner(mut result, right, left)
	}
	value.base = result
	value.size = size
}

// The nested mul_inner from Big32x40::mul_digits; FloatDigits is its &[u32].
fn float_mul_inner(mut result [40]u32, aa FloatDigits, bb FloatDigits) int {
	mut result_size := 0
	for i in 0 .. aa.len {
		a := unsafe { aa.data[i] }
		if a == 0 { continue }
		mut size := bb.len
		mut carry := u32(0)
		for j in 0 .. bb.len {
			b := unsafe { bb.data[j] }
			// FullOps::full_mul_add cannot overflow: u32*a + two u32
			// addends is at most u64::MAX.
			product := u64(a) * u64(b) + u64(result[i + j]) + u64(carry)
			result[i + j] = u32(product)
			carry = u32(product >> 32)
		}
		if carry > 0 {
			result[i + size] = carry
			size++
		}
		if result_size < i + size { result_size = i + size }
	}
	return result_size
}

// Divides itself by a digit-sized other and returns the remainder. The quotient
// remains in the receiver, matching the Rust (&mut self, remainder) result.
fn (mut value FloatBig32x40) div_rem_small(other u32) u32 {
	assert other > 0
	mut borrow := u32(0)
	for i := value.size - 1; i >= 0; i-- {
		// FullOps::full_div_rem: borrow*2^32 + digit = quotient*other + remainder.
		assert borrow < other
		// This cannot overflow; the output is at most other * (2^32 - 1).
		lhs := (u64(borrow) << 32) | u64(value.base[i])
		value.base[i] = u32(lhs / u64(other))
		borrow = u32(lhs % u64(other))
	}
	return borrow
}

// Rust PartialEq compares the whole digit array, independent of tracked size.
fn (value &FloatBig32x40) equals(other &FloatBig32x40) bool {
	return value.base == other.base
}

// Rust Ord compares the reversed active digit slices lexicographically.
fn (value &FloatBig32x40) cmp(other &FloatBig32x40) int {
	size := if value.size > other.size { value.size } else { other.size }
	for i := size - 1; i >= 0; i-- {
		if value.base[i] < other.base[i] { return -1 }
		if value.base[i] > other.base[i] { return 1 }
	}
	return 0
}

// The explicit Rust Clone copies only allocation-free fixed-array storage.
fn (value &FloatBig32x40) clone() FloatBig32x40 {
	return FloatBig32x40{ size: value.size, base: value.base }
}
