module codex_utils_elapsed

// Original Big32x40 tests from Rust 1.95.0 coretests/tests/num/bignum.rs
// and coretests/tests/num/flt2dec/strategy/dragon.rs, commit
// 59807616e1fa2540724bfbac14d7976d7e4a3860; see LICENSE-RUST-MIT.

fn test_bit_length_32x40() {
	for i in 0 .. 32 * 40 {
		// 010000...000
		mut value := FloatBig32x40.from_small(1)
		value.mul_pow2(i)
		assert value.bit_length() == i + 1
	}
	for i in 1 .. 32 * 40 - 1 {
		// 010000...001
		mut value := FloatBig32x40.from_small(1)
		value.mul_pow2(i)
		one := FloatBig32x40.from_small(1)
		value.add(&one)
		assert value.bit_length() == i + 1
		// 110000...000
		mut doubled := FloatBig32x40.from_small(3)
		doubled.mul_pow2(i)
		assert doubled.bit_length() == i + 2
	}
	assert FloatBig32x40.from_small(0).bit_length() == 0
	assert FloatBig32x40.from_small(1).bit_length() == 1
	assert FloatBig32x40.from_small(5).bit_length() == 3
	assert FloatBig32x40.from_small(0x18).bit_length() == 5
	assert FloatBig32x40.from_u64(0x4073).bit_length() == 15
	assert FloatBig32x40.from_u64(0xffffff).bit_length() == 24
	assert FloatBig32x40.from_u64(u64(0xffffffffffffffff)).bit_length() == 64
}

fn test_mul_pow10() {
	mut previous := FloatBig32x40.from_small(1)
	for i in 1 .. 340 {
		mut current := FloatBig32x40.from_small(1)
		float_mul_pow10(mut current, i)
		mut expected := previous.clone()
		expected.mul_small(10)
		assert current.equals(&expected)
		previous = current
	}
}
