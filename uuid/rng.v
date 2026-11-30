module uuid

import crypto.rand
import encoding.binary
import math.unsigned

// uuid 1.20.0 src/rng.rs: native getrandom feature implementation.
// V's crypto.rand.read supplies the same OS-randomness boundary. The byte
// buffers and native-endian conversions preserve the source RngImp methods.
fn rng_u128() unsigned.Uint128 {
	mut bytes := [16]u8{}
	rand.read(mut bytes[..]) or {
		// NB: getrandom::Error has no source; this is adequate display.
		panic('could not retrieve random bytes for uuid: ${err}')
	}
	$if little_endian {
		return unsigned.uint128_new(binary.little_endian_u64(bytes[..8]), binary.little_endian_u64(bytes[8..]))
	} $else {
		return unsigned.uint128_new(binary.big_endian_u64(bytes[8..]), binary.big_endian_u64(bytes[..8]))
	}
}

fn rng_u64() u64 {
	mut bytes := [8]u8{}
	rand.read(mut bytes[..]) or {
		// NB: getrandom::Error has no source; this is adequate display.
		panic('could not retrieve random bytes for uuid: ${err}')
	}
	$if little_endian {
		return binary.little_endian_u64(bytes[..])
	} $else {
		return binary.big_endian_u64(bytes[..])
	}
}

fn rng_u16() u16 {
	mut bytes := [2]u8{}
	rand.read(mut bytes[..]) or {
		// NB: getrandom::Error has no source; this is adequate display.
		panic('could not retrieve random bytes for uuid: ${err}')
	}
	$if little_endian {
		return binary.little_endian_u16(bytes[..])
	} $else {
		return binary.big_endian_u16(bytes[..])
	}
}

// The fixed-byte encoding of Rust's u128::to_be_bytes for V's Copy Uint128.
fn u128_to_be_bytes(value unsigned.Uint128) [16]u8 {
	return [u8(value.hi >> 56), u8(value.hi >> 48), u8(value.hi >> 40), u8(value.hi >> 32),
		u8(value.hi >> 24), u8(value.hi >> 16), u8(value.hi >> 8), u8(value.hi), u8(value.lo >> 56),
		u8(value.lo >> 48), u8(value.lo >> 40), u8(value.lo >> 32), u8(value.lo >> 24),
		u8(value.lo >> 16), u8(value.lo >> 8), u8(value.lo)]!
}
