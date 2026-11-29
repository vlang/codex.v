module codex_utils_elapsed

import math

// Rust 1.95.0 dependency translation, commit
// 59807616e1fa2540724bfbac14d7976d7e4a3860; see LICENSE-RUST-MIT.
// Sources: core/src/num/flt2dec/decoder.rs, RawFloat::integer_decode in
// core/src/num/dec2flt/float.rs, and f64::classify in core/src/num/f64.rs.
// DecodableFloat is instantiated for f64, the type used by elapsed formatting.

// Decoded unsigned finite value. The original value is mant * 2^exp.
// Any value from (mant-minus)*2^exp to (mant+plus)*2^exp rounds to it;
// bounds are included only when inclusive is true.
struct FloatDecoded {
	mant  u64 // The scaled mantissa.
	minus u64 // The lower error range.
	plus  u64 // The upper error range.
	exp   i16 // The shared exponent in base 2.
	// In IEEE 754 the error range is inclusive when the original mantissa is even.
	inclusive bool
}

enum FloatDecodedKind {
	nan      // Not-a-number.
	infinite // Either positive or negative infinity.
	zero     // Either positive or negative zero.
	finite   // A finite number with further decoded fields.
}

// Allocation-free tagged representation of Rust FullDecoded.
struct FloatFullDecoded {
	kind   FloatDecodedKind
	finite FloatDecoded
}

// Returns (m, p, s) such that s*m*2^p is the original float. For zero,
// p = -(EXP_BIAS + SIG_BITS). For infinity/NaN, p = EXP_SAT-EXP_BIAS-SIG_BITS.
// Subnormal mantissas shift one bit left. Other values include the explicit
// mantissa bit without shifting. s is only ever +/-1.
fn float_integer_decode(v f64) (u64, i16, i8) {
	bits := math.f64_bits(v)
	sign := if bits >> 63 == 0 { i8(1) } else { i8(-1) }
	mut exponent := i16((bits & u64(0x7ff0000000000000)) >> 52)
	mantissa := if exponent == 0 {
		(bits & u64(0x000fffffffffffff)) << 1
	} else {
		(bits & u64(0x000fffffffffffff)) | (u64(1) << 52)
	}
	// Exponent bias + mantissa shift.
	exponent -= 1023 + 52
	return mantissa, exponent, sign
}

// Returns a sign (true when negative) and the decoded value.
fn float_decode(v f64) (bool, FloatFullDecoded) {
	mant, exp, sign := float_integer_decode(v)
	even := mant & 1 == 0
	bits := math.f64_bits(v)
	fraction := bits & u64(0x000fffffffffffff)
	exponent := bits & u64(0x7ff0000000000000)
	// f64::classify uses these direct bit tests. Rust formerly worked around
	// buggy x87 code generation (rust-lang/rust#114479), but later LLVM
	// versions made the elaborate workaround indistinguishable from them.
	decoded := if exponent == u64(0x7ff0000000000000) {
		FloatFullDecoded{ kind: if fraction == 0 { .infinite } else { .nan } }
	} else if exponent == 0 && fraction == 0 {
		FloatFullDecoded{ kind: .zero }
	} else if exponent == 0 {
		// Neighbors: (mant-2, exp) -- (mant, exp) -- (mant+2, exp).
		// integer_decode preserves the exponent, so subnormal mantissas are scaled.
		FloatFullDecoded{ kind: .finite, finite: FloatDecoded{ mant: mant, minus: 1, plus: 1, exp: exp, inclusive: even } }
	} else {
		// f64::MIN_POSITIVE.integer_decode().0 is the explicit mantissa bit.
		if mant == u64(1) << 52 {
			// Neighbors: (maxmant, exp-1) -- (minnormmant, exp) -- (minnormmant+1, exp),
			// where maxmant = minnormmant*2-1.
			FloatFullDecoded{ kind: .finite, finite: FloatDecoded{ mant: mant << 2, minus: 1, plus: 2, exp: exp - 2, inclusive: even } }
		} else {
			// Neighbors: (mant-1, exp) -- (mant, exp) -- (mant+1, exp).
			FloatFullDecoded{ kind: .finite, finite: FloatDecoded{ mant: mant << 1, minus: 1, plus: 1, exp: exp - 1, inclusive: even } }
		}
	}
	return sign < 0, decoded
}
