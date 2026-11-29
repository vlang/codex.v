module uuid

// Copyright 2013-2014 The Rust Project Developers.
// Copyright 2018 The Uuid Project Developers.
// See COPYRIGHT. Licensed under Apache-2.0 OR MIT; see LICENSE-APACHE and LICENSE-MIT.

import math.unsigned

// Source: uuid 1.20.0 src/builder.rs. Rust's builder owns a Copy UUID;
// mutating builder methods preserve that field while Uuid stays immutable publicly.
// A builder for creating a UUID.
//
// This type is useful if you need to mutate individual fields of a [`Uuid`]
// while constructing it. Since the [`Uuid`] type is `Copy`, it doesn't offer
// any methods to mutate in place. They live on the `Builder` instead.
//
// The `Builder` type also always exposes APIs to construct [`Uuid`]s for any
// version without needing crate features or additional dependencies. It's a
// lower-level API than the methods on [`Uuid`].
//
// # Examples
//
// Creating a version 4 UUID from externally generated random bytes:
//
// ```rust
// # use uuid::{Builder, Version, Variant};
// # let rng = || [
// #     70, 235, 208, 238, 14, 109, 67, 201, 185, 13, 204, 195, 90,
// # 145, 63, 62,
// # ];
// let random_bytes = rng();
//
// let uuid = Builder::from_random_bytes(random_bytes).into_uuid();
//
// assert_eq!(Some(Version::Random), uuid.get_version());
// assert_eq!(Variant::RFC4122, uuid.get_variant());
// ```
pub struct Builder {
mut:
	value Uuid
}

// The 'nil UUID' (all zeros).
//
// The nil UUID is a special form of UUID that is specified to have all
// 128 bits set to zero.
//
// # References
//
// * [Nil UUID in RFC 9562](https://www.ietf.org/rfc/rfc9562.html#section-5.9)
//
// # Examples
//
// Basic usage:
//
// ```rust
// # use uuid::Uuid;
// let uuid = Uuid::nil();
//
// assert_eq!(
//     "00000000-0000-0000-0000-000000000000",
//     uuid.hyphenated().to_string(),
// );
// ```
pub fn Uuid.nil() Uuid {
	return Uuid.from_bytes([16]u8{})
}

// The 'max UUID' (all ones).
//
// The max UUID is a special form of UUID that is specified to have all
// 128 bits set to one.
//
// # References
//
// * [Max UUID in RFC 9562](https://www.ietf.org/rfc/rfc9562.html#section-5.10)
//
// # Examples
//
// Basic usage:
//
// ```rust
// # use uuid::Uuid;
// let uuid = Uuid::max();
//
// assert_eq!(
//     "ffffffff-ffff-ffff-ffff-ffffffffffff",
//     uuid.hyphenated().to_string(),
// );
// ```
pub fn Uuid.max() Uuid {
	return Uuid.from_bytes([16]u8{init: 0xff})
}

// Creates a UUID from four field values.
//
// # Examples
//
// Basic usage:
//
// ```rust
// # use uuid::Uuid;
// let d1 = 0xa1a2a3a4;
// let d2 = 0xb1b2;
// let d3 = 0xc1c2;
// let d4 = [0xd1, 0xd2, 0xd3, 0xd4, 0xd5, 0xd6, 0xd7, 0xd8];
//
// let uuid = Uuid::from_fields(d1, d2, d3, &d4);
//
// assert_eq!(
//     "a1a2a3a4-b1b2-c1c2-d1d2-d3d4d5d6d7d8",
//     uuid.hyphenated().to_string(),
// );
// ```
pub fn Uuid.from_fields(d1 u32, d2 u16, d3 u16, d4 &[8]u8) Uuid {
	return Uuid.from_bytes([u8(d1 >> 24), u8(d1 >> 16), u8(d1 >> 8), u8(d1), u8(d2 >> 8), u8(d2),
		u8(d3 >> 8), u8(d3), d4[0], d4[1], d4[2], d4[3], d4[4], d4[5], d4[6], d4[7]]!)
}

// Creates a UUID from four field values in little-endian order.
//
// The bytes in the `d1`, `d2` and `d3` fields will be flipped to convert
// into big-endian order. This is based on the endianness of the UUID,
// rather than the target environment so bytes will be flipped on both
// big and little endian machines.
//
// # Examples
//
// Basic usage:
//
// ```rust
// # use uuid::Uuid;
// let d1 = 0xa1a2a3a4;
// let d2 = 0xb1b2;
// let d3 = 0xc1c2;
// let d4 = [0xd1, 0xd2, 0xd3, 0xd4, 0xd5, 0xd6, 0xd7, 0xd8];
//
// let uuid = Uuid::from_fields_le(d1, d2, d3, &d4);
//
// assert_eq!(
//     "a4a3a2a1-b2b1-c2c1-d1d2-d3d4d5d6d7d8",
//     uuid.hyphenated().to_string(),
// );
// ```
pub fn Uuid.from_fields_le(d1 u32, d2 u16, d3 u16, d4 &[8]u8) Uuid {
	return Uuid.from_bytes([u8(d1), u8(d1 >> 8), u8(d1 >> 16), u8(d1 >> 24), u8(d2), u8(d2 >> 8),
		u8(d3), u8(d3 >> 8), d4[0], d4[1], d4[2], d4[3], d4[4], d4[5], d4[6], d4[7]]!)
}

// Creates a UUID from a 128bit value.
//
// # Examples
//
// Basic usage:
//
// ```rust
// # use uuid::Uuid;
// let v = 0xa1a2a3a4b1b2c1c2d1d2d3d4d5d6d7d8u128;
//
// let uuid = Uuid::from_u128(v);
//
// assert_eq!(
//     "a1a2a3a4-b1b2-c1c2-d1d2-d3d4d5d6d7d8",
//     uuid.hyphenated().to_string(),
// );
// ```
pub fn Uuid.from_u128(value unsigned.Uint128) Uuid {
	return Uuid.from_bytes(u128_to_be_bytes(value))
}

// Creates a UUID from a 128bit value in little-endian order.
//
// The entire value will be flipped to convert into big-endian order.
// This is based on the endianness of the UUID, rather than the target
// environment so bytes will be flipped on both big and little endian
// machines.
//
// # Examples
//
// Basic usage:
//
// ```rust
// # use uuid::Uuid;
// let v = 0xa1a2a3a4b1b2c1c2d1d2d3d4d5d6d7d8u128;
//
// let uuid = Uuid::from_u128_le(v);
//
// assert_eq!(
//     "d8d7d6d5-d4d3-d2d1-c2c1-b2b1a4a3a2a1",
//     uuid.hyphenated().to_string(),
// );
// ```
pub fn Uuid.from_u128_le(value unsigned.Uint128) Uuid {
	return Uuid.from_bytes(u128_to_be_bytes(value.reverse_bytes()))
}

// Creates a UUID from two 64bit values.
//
// # Examples
//
// Basic usage:
//
// ```rust
// # use uuid::Uuid;
// let hi = 0xa1a2a3a4b1b2c1c2u64;
// let lo = 0xd1d2d3d4d5d6d7d8u64;
//
// let uuid = Uuid::from_u64_pair(hi, lo);
//
// assert_eq!(
//     "a1a2a3a4-b1b2-c1c2-d1d2-d3d4d5d6d7d8",
//     uuid.hyphenated().to_string(),
// );
// ```
pub fn Uuid.from_u64_pair(high_bits u64, low_bits u64) Uuid {
	return Uuid.from_u128(unsigned.uint128_new(low_bits, high_bits))
}

// Creates a UUID using the supplied bytes.
//
// # Errors
//
// This function will return an error if `b` has any length other than 16.
//
// # Examples
//
// Basic usage:
//
// ```rust
// # fn main() -> Result<(), uuid::Error> {
// # use uuid::Uuid;
// let bytes = [
//     0xa1, 0xa2, 0xa3, 0xa4,
//     0xb1, 0xb2,
//     0xc1, 0xc2,
//     0xd1, 0xd2, 0xd3, 0xd4, 0xd5, 0xd6, 0xd7, 0xd8,
// ];
//
// let uuid = Uuid::from_slice(&bytes)?;
//
// assert_eq!(
//     "a1a2a3a4-b1b2-c1c2-d1d2-d3d4d5d6d7d8",
//     uuid.hyphenated().to_string(),
// );
// # Ok(())
// # }
// ```
pub fn Uuid.from_slice(input &[]u8) !Uuid {
	if input.len != 16 { return Error{ kind: .parse_byte_length, len: input.len } }
	mut bytes := [16]u8{}
	for index in 0 .. 16 { bytes[index] = (*input)[index] }
	return Uuid.from_bytes(bytes)
}

// Creates a UUID using the supplied bytes in little endian order.
//
// The individual fields encoded in the buffer will be flipped.
//
// # Errors
//
// This function will return an error if `b` has any length other than 16.
//
// # Examples
//
// Basic usage:
//
// ```rust
// # fn main() -> Result<(), uuid::Error> {
// # use uuid::Uuid;
// let bytes = [
//     0xa1, 0xa2, 0xa3, 0xa4,
//     0xb1, 0xb2,
//     0xc1, 0xc2,
//     0xd1, 0xd2, 0xd3, 0xd4, 0xd5, 0xd6, 0xd7, 0xd8,
// ];
//
// let uuid = Uuid::from_slice_le(&bytes)?;
//
// assert_eq!(
//     uuid.hyphenated().to_string(),
//     "a4a3a2a1-b2b1-c2c1-d1d2-d3d4d5d6d7d8"
// );
// # Ok(())
// # }
// ```
pub fn Uuid.from_slice_le(input &[]u8) !Uuid {
	if input.len != 16 { return Error{ kind: .parse_byte_length, len: input.len } }
	mut bytes := [16]u8{}
	for index in 0 .. 16 { bytes[index] = (*input)[index] }
	return Uuid.from_bytes_le(bytes)
}

// Creates a UUID using the supplied bytes.
//
// # Examples
//
// Basic usage:
//
// ```rust
// # fn main() -> Result<(), uuid::Error> {
// # use uuid::Uuid;
// let bytes = [
//     0xa1, 0xa2, 0xa3, 0xa4,
//     0xb1, 0xb2,
//     0xc1, 0xc2,
//     0xd1, 0xd2, 0xd3, 0xd4, 0xd5, 0xd6, 0xd7, 0xd8,
// ];
//
// let uuid = Uuid::from_bytes(bytes);
//
// assert_eq!(
//     uuid.hyphenated().to_string(),
//     "a1a2a3a4-b1b2-c1c2-d1d2-d3d4d5d6d7d8"
// );
// # Ok(())
// # }
// ```
pub fn Uuid.from_bytes(bytes [16]u8) Uuid {
	return Uuid{ bytes: bytes }
}

// Creates a UUID using the supplied bytes in little endian order.
//
// Note that ordering is applied to each _field_, rather than to the bytes as a whole.
// This ordering is compatible with Microsoft's mixed endian GUID format.
//
// # Examples
//
// Basic usage:
//
// ```rust
// # fn main() -> Result<(), uuid::Error> {
// # use uuid::Uuid;
// let bytes = [
//     0xa1, 0xa2, 0xa3, 0xa4,
//     0xb1, 0xb2,
//     0xc1, 0xc2,
//     0xd1, 0xd2, 0xd3, 0xd4, 0xd5, 0xd6, 0xd7, 0xd8,
// ];
//
// let uuid = Uuid::from_bytes_le(bytes);
//
// assert_eq!(
//     "a4a3a2a1-b2b1-c2c1-d1d2-d3d4d5d6d7d8",
//     uuid.hyphenated().to_string(),
// );
// # Ok(())
// # }
// ```
pub fn Uuid.from_bytes_le(b [16]u8) Uuid {
	return Uuid{
		bytes: [b[3], b[2], b[1], b[0], b[5], b[4], b[7], b[6], b[8], b[9], b[10], b[11], b[12],
			b[13], b[14], b[15]]!
	}
}

// Creates a reference to a UUID from a reference to the supplied bytes.
//
// # Examples
//
// Basic usage:
//
// ```rust
// # fn main() -> Result<(), uuid::Error> {
// # use uuid::Uuid;
// let bytes = [
//     0xa1, 0xa2, 0xa3, 0xa4,
//     0xb1, 0xb2,
//     0xc1, 0xc2,
//     0xd1, 0xd2, 0xd3, 0xd4, 0xd5, 0xd6, 0xd7, 0xd8,
// ];
//
// let uuid = Uuid::from_bytes_ref(&bytes);
//
// assert_eq!(
//     uuid.hyphenated().to_string(),
//     "a1a2a3a4-b1b2-c1c2-d1d2-d3d4d5d6d7d8"
// );
//
// assert!(std::ptr::eq(
//     uuid as *const Uuid as *const u8,
//     &bytes as *const [u8; 16] as *const u8,
// ));
// # Ok(())
// # }
// ```
pub fn Uuid.from_bytes_ref(bytes &[16]u8) &Uuid {
	// The source's unsafe_transmute_ref!: both representations contain exactly
	// the same 16 bytes, with the same alignment and no additional fields.
	return unsafe { &Uuid(bytes) }
}

// NOTE: There is no from_u128_ref because in little-endian environments the
// value is not properly encoded. Callers would need to use to_be themselves.

// Creates a `Builder` using the supplied bytes.
//
// # Examples
//
// Basic usage:
//
// ```rust
// # use uuid::Builder;
// let bytes = [
//     0xa1, 0xa2, 0xa3, 0xa4,
//     0xb1, 0xb2,
//     0xc1, 0xc2,
//     0xd1, 0xd2, 0xd3, 0xd4, 0xd5, 0xd6, 0xd7, 0xd8,
// ];
//
// let uuid = Builder::from_bytes(bytes).into_uuid();
//
// assert_eq!(
//     "a1a2a3a4-b1b2-c1c2-d1d2-d3d4d5d6d7d8",
//     uuid.hyphenated().to_string(),
// );
// ```
pub fn Builder.from_bytes(bytes [16]u8) Builder {
	return Builder{ value: Uuid.from_bytes(bytes) }
}

// Creates a `Builder` using the supplied bytes in little endian order.
//
// The individual fields encoded in the buffer will be flipped.
//
// # Examples
//
// Basic usage:
//
// ```rust
// # fn main() -> Result<(), uuid::Error> {
// # use uuid::{Builder, Uuid};
// let bytes = [
//     0xa1, 0xa2, 0xa3, 0xa4,
//     0xb1, 0xb2,
//     0xc1, 0xc2,
//     0xd1, 0xd2, 0xd3, 0xd4, 0xd5, 0xd6, 0xd7, 0xd8,
// ];
//
// let uuid = Builder::from_bytes_le(bytes).into_uuid();
//
// assert_eq!(
//     "a4a3a2a1-b2b1-c2c1-d1d2-d3d4d5d6d7d8",
//     uuid.hyphenated().to_string(),
// );
// # Ok(())
// # }
// ```
pub fn Builder.from_bytes_le(bytes [16]u8) Builder {
	return Builder{ value: Uuid.from_bytes_le(bytes) }
}

// Creates a `Builder` for a version 1 UUID using the supplied timestamp, counter, and node ID.
pub fn Builder.from_gregorian_timestamp(ticks u64, counter u16, node_id &[6]u8) Builder {
	return Builder{ value: encode_gregorian_timestamp(ticks, counter, node_id) }
}

// Creates a `Builder` for a version 3 UUID using the supplied MD5 hashed bytes.
pub fn Builder.from_md5_bytes(bytes [16]u8) Builder {
	return Builder.from_bytes(bytes).with_variant(.rfc4122).with_version(.md5)
}

// Creates a `Builder` for a version 4 UUID using the supplied random bytes.
//
// This method assumes the bytes are already sufficiently random, it will only
// set the appropriate bits for the UUID version and variant.
//
// # Examples
//
// ```rust
// # use uuid::{Builder, Variant, Version};
// # let rng = || [
// #     70, 235, 208, 238, 14, 109, 67, 201, 185, 13, 204, 195, 90,
// # 145, 63, 62,
// # ];
// let random_bytes = rng();
// let uuid = Builder::from_random_bytes(random_bytes).into_uuid();
//
// assert_eq!(Some(Version::Random), uuid.get_version());
// assert_eq!(Variant::RFC4122, uuid.get_variant());
// ```
pub fn Builder.from_random_bytes(bytes [16]u8) Builder {
	return Builder.from_bytes(bytes).with_variant(.rfc4122).with_version(.random)
}

// Creates a `Builder` for a version 5 UUID using the supplied SHA-1 hashed bytes.
//
// This method assumes the bytes are already a SHA-1 hash, it will only set the appropriate
// bits for the UUID version and variant.
pub fn Builder.from_sha1_bytes(bytes [16]u8) Builder {
	return Builder.from_bytes(bytes).with_variant(.rfc4122).with_version(.sha1)
}

// Creates a `Builder` for a version 6 UUID using the supplied timestamp, counter, and node ID.
//
// This method will encode the ticks, counter, and node ID in a sortable UUID.
pub fn Builder.from_sorted_gregorian_timestamp(ticks u64, counter u16, node_id &[6]u8) Builder {
	return Builder{ value: encode_sorted_gregorian_timestamp(ticks, counter, node_id) }
}

// Creates a `Builder` for a version 7 UUID using the supplied Unix timestamp and counter bytes.
//
// This method will set the variant field within the counter bytes without attempting to shift
// the data around it. Callers using the counter as a monotonic value should be careful not to
// store significant data in the 2 least significant bits of the 3rd byte.
//
// # Examples
//
// Creating a UUID using the current system timestamp:
//
// ```rust
// use std::time::{Duration, SystemTime};
// # fn main() -> Result<(), Box<dyn std::error::Error>> {
// # use uuid::{Builder, Uuid, Variant, Version, Timestamp, NoContext};
// # let rng = || [
// #     70, 235, 208, 238, 14, 109, 67, 201, 185, 13
// # ];
// let ts = SystemTime::now().duration_since(SystemTime::UNIX_EPOCH)?;
//
// let random_bytes = rng();
//
// let uuid = Builder::from_unix_timestamp_millis(ts.as_millis().try_into()?, &random_bytes).into_uuid();
//
// assert_eq!(Some(Version::SortRand), uuid.get_version());
// assert_eq!(Variant::RFC4122, uuid.get_variant());
// # Ok(())
// # }
// ```
pub fn Builder.from_unix_timestamp_millis(millis u64, counter_random_bytes &[10]u8) Builder {
	return Builder{ value: encode_unix_timestamp_millis(millis, counter_random_bytes) }
}

// Creates a `Builder` for a version 8 UUID using the supplied user-defined bytes.
//
// This method won't interpret the given bytes in any way, except to set the appropriate
// bits for the UUID version and variant.
pub fn Builder.from_custom_bytes(bytes [16]u8) Builder {
	return Builder.from_bytes(bytes).with_variant(.rfc4122).with_version(.custom)
}

// Creates a `Builder` using the supplied bytes.
//
// # Errors
//
// This function will return an error if `b` has any length other than 16.
//
// # Examples
//
// Basic usage:
//
// ```rust
// # use uuid::Builder;
// # fn main() -> Result<(), uuid::Error> {
// let bytes = [
//     0xa1, 0xa2, 0xa3, 0xa4,
//     0xb1, 0xb2,
//     0xc1, 0xc2,
//     0xd1, 0xd2, 0xd3, 0xd4, 0xd5, 0xd6, 0xd7, 0xd8,
// ];
//
// let uuid = Builder::from_slice(&bytes)?.into_uuid();
//
// assert_eq!(
//     "a1a2a3a4-b1b2-c1c2-d1d2-d3d4d5d6d7d8",
//     uuid.hyphenated().to_string(),
// );
// # Ok(())
// # }
// ```
pub fn Builder.from_slice(bytes &[]u8) !Builder {
	return Builder{ value: Uuid.from_slice(bytes)! }
}

// Creates a `Builder` using the supplied bytes in little endian order.
//
// The individual fields encoded in the buffer will be flipped.
//
// # Errors
//
// This function will return an error if `b` has any length other than 16.
//
// # Examples
//
// Basic usage:
//
// ```rust
// # use uuid::Builder;
// # fn main() -> Result<(), uuid::Error> {
// let bytes = [
//     0xa1, 0xa2, 0xa3, 0xa4,
//     0xb1, 0xb2,
//     0xc1, 0xc2,
//     0xd1, 0xd2, 0xd3, 0xd4, 0xd5, 0xd6, 0xd7, 0xd8,
// ];
//
// let uuid = Builder::from_slice_le(&bytes)?.into_uuid();
//
// assert_eq!(
//     "a4a3a2a1-b2b1-c2c1-d1d2-d3d4d5d6d7d8",
//     uuid.hyphenated().to_string(),
// );
// # Ok(())
// # }
// ```
pub fn Builder.from_slice_le(bytes &[]u8) !Builder {
	return Builder{ value: Uuid.from_slice_le(bytes)! }
}

// Creates a `Builder` from four field values.
//
// # Examples
//
// Basic usage:
//
// ```rust
// # use uuid::Builder;
// let d1 = 0xa1a2a3a4;
// let d2 = 0xb1b2;
// let d3 = 0xc1c2;
// let d4 = [0xd1, 0xd2, 0xd3, 0xd4, 0xd5, 0xd6, 0xd7, 0xd8];
//
// let uuid = Builder::from_fields(d1, d2, d3, &d4).into_uuid();
//
// assert_eq!(
//     uuid.hyphenated().to_string(),
//     "a1a2a3a4-b1b2-c1c2-d1d2-d3d4d5d6d7d8"
// );
// ```
pub fn Builder.from_fields(d1 u32, d2 u16, d3 u16, d4 &[8]u8) Builder {
	return Builder{ value: Uuid.from_fields(d1, d2, d3, d4) }
}

// Creates a `Builder` from four field values.
//
// # Examples
//
// Basic usage:
//
// ```rust
// # use uuid::Builder;
// let d1 = 0xa1a2a3a4;
// let d2 = 0xb1b2;
// let d3 = 0xc1c2;
// let d4 = [0xd1, 0xd2, 0xd3, 0xd4, 0xd5, 0xd6, 0xd7, 0xd8];
//
// let uuid = Builder::from_fields_le(d1, d2, d3, &d4).into_uuid();
//
// assert_eq!(
//     uuid.hyphenated().to_string(),
//     "a4a3a2a1-b2b1-c2c1-d1d2-d3d4d5d6d7d8"
// );
// ```
pub fn Builder.from_fields_le(d1 u32, d2 u16, d3 u16, d4 &[8]u8) Builder {
	return Builder{ value: Uuid.from_fields_le(d1, d2, d3, d4) }
}

// Creates a `Builder` from a 128bit value.
//
// # Examples
//
// Basic usage:
//
// ```rust
// # use uuid::Builder;
// let v = 0xa1a2a3a4b1b2c1c2d1d2d3d4d5d6d7d8u128;
//
// let uuid = Builder::from_u128(v).into_uuid();
//
// assert_eq!(
//     "a1a2a3a4-b1b2-c1c2-d1d2-d3d4d5d6d7d8",
//     uuid.hyphenated().to_string(),
// );
// ```
pub fn Builder.from_u128(value unsigned.Uint128) Builder {
	return Builder{ value: Uuid.from_u128(value) }
}

// Creates a UUID from a 128bit value in little-endian order.
//
// # Examples
//
// Basic usage:
//
// ```rust
// # use uuid::Builder;
// let v = 0xa1a2a3a4b1b2c1c2d1d2d3d4d5d6d7d8u128;
//
// let uuid = Builder::from_u128_le(v).into_uuid();
//
// assert_eq!(
//     "d8d7d6d5-d4d3-d2d1-c2c1-b2b1a4a3a2a1",
//     uuid.hyphenated().to_string(),
// );
// ```
pub fn Builder.from_u128_le(value unsigned.Uint128) Builder {
	return Builder{ value: Uuid.from_u128_le(value) }
}

// Creates a `Builder` with an initial [`Uuid::nil`].
//
// # Examples
//
// Basic usage:
//
// ```rust
// # use uuid::Builder;
// let uuid = Builder::nil().into_uuid();
//
// assert_eq!(
//     "00000000-0000-0000-0000-000000000000",
//     uuid.hyphenated().to_string(),
// );
// ```
pub fn Builder.nil() Builder {
	return Builder{ value: Uuid.nil() }
}

// Specifies the variant of the UUID.
pub fn (mut builder Builder) set_variant(variant Variant) &Builder {
	builder = Builder{ value: builder.value }.with_variant(variant)
	return &builder
}

// Specifies the variant of the UUID.
pub fn (builder Builder) with_variant(variant Variant) Builder {
	mut result := builder
	byte := result.value.bytes[8]
	result.value.bytes[8] = match variant {
		.ncs { byte & 0x7f }
		.rfc4122 { (byte & 0x3f) | 0x80 }
		.microsoft { (byte & 0x1f) | 0xc0 }
		.future { byte | 0xe0 }
	}
	return result
}

// Specifies the version number of the UUID.
pub fn (mut builder Builder) set_version(version Version) &Builder {
	builder = Builder{ value: builder.value }.with_version(version)
	return &builder
}

// Specifies the version number of the UUID.
pub fn (builder Builder) with_version(version Version) Builder {
	mut result := builder
	result.value.bytes[6] = (result.value.bytes[6] & 0x0f) | (u8(version) << 4)
	return result
}

// Get a reference to the underlying [`Uuid`].
//
// # Examples
//
// Basic usage:
//
// ```rust
// # use uuid::Builder;
// let builder = Builder::nil();
//
// let uuid1 = builder.as_uuid();
// let uuid2 = builder.as_uuid();
//
// assert_eq!(uuid1, uuid2);
// ```
pub fn (builder &Builder) as_uuid() &Uuid {
	return &builder.value
}

// Convert the builder into a [`Uuid`].
//
// # Examples
//
// Basic usage:
//
// ```rust
// # use uuid::Builder;
// let uuid = Builder::nil().into_uuid();
//
// assert_eq!(
//     uuid.hyphenated().to_string(),
//     "00000000-0000-0000-0000-000000000000"
// );
// ```
pub fn (builder Builder) into_uuid() Uuid {
	return builder.value
}

// Deprecated source aliases, retained at the same forwarding boundary.
pub fn Builder.from_rfc4122_timestamp(ticks u64, counter u16, node_id &[6]u8) Builder {
	return Builder.from_gregorian_timestamp(ticks, counter, node_id)
}

pub fn Builder.from_sorted_rfc4122_timestamp(ticks u64, counter u16, node_id &[6]u8) Builder {
	return Builder.from_sorted_gregorian_timestamp(ticks, counter, node_id)
}

// The source Builder derives Debug but not Clone/Copy: owned builder methods
// consume the V value, while as_uuid and set_* use explicit borrows.
pub fn (builder &Builder) debug_fmt[F](mut formatter F) ! {
	name := 'Builder'
	formatter.debug_tuple_field1_finish(&name, builder.value)!
}
