module uuid

// Copyright 2013-2014 The Rust Project Developers.
// Copyright 2018 The Uuid Project Developers.
// See COPYRIGHT. Licensed under Apache-2.0 OR MIT; see LICENSE-APACHE and LICENSE-MIT.

import encoding.binary
import math.unsigned

// Source: uuid 1.20.0, c3346ddf2a78ecadefbadaa83d22e263342745ca, src/lib.rs.
// The private fixed-size storage preserves Rust's Copy, Eq, Ord and Hash.
// The native std, v4, v7 and getrandom feature paths are translated here.
// A 128-bit (16 byte) buffer containing the UUID.
//
// # ABI
//
// The `Bytes` type is always guaranteed to be have the same ABI as [`Uuid`].
pub type Bytes = [16]u8

// The version of the UUID, denoting the generating algorithm.
//
// # References
//
// * [Version Field in RFC 9562](https://www.ietf.org/rfc/rfc9562.html#section-4.2)
pub enum Version as u8 {
	// The "nil" (all zeros) UUID.
	nil = 0
	// Version 1: Timestamp and node ID.
	mac = 1
	// Version 2: DCE Security.
	dce = 2
	// Version 3: MD5 hash.
	md5 = 3
	// Version 4: Random.
	random = 4
	// Version 5: SHA-1 hash.
	sha1 = 5
	// Version 6: Sortable timestamp and node ID.
	sort_mac = 6
	// Version 7: Timestamp and random.
	sort_rand = 7
	// Version 8: Custom.
	custom = 8
	// The "max" (all ones) UUID.
	max = 0xff
}

// The reserved variants of UUIDs.
//
// # References
//
// * [Variant Field in RFC 9562](https://www.ietf.org/rfc/rfc9562.html#section-4.1)
pub enum Variant as u8 {
	// Reserved by the NCS for backward compatibility.
	ncs
	// As described in RFC 9562 (default); the name is retained for compatibility.
	rfc4122
	// Reserved by Microsoft for backward compatibility.
	microsoft
	// Reserved for future expansion.
	future
}

// A Universally Unique Identifier (UUID).
//
// # Examples
//
// Parse a UUID given in the simple format and print it as a urn:
//
// ```rust
// # use uuid::Uuid;
// # fn main() -> Result<(), uuid::Error> {
// let my_uuid = Uuid::parse_str("a1a2a3a4b1b2c1c2d1d2d3d4d5d6d7d8")?;
//
// println!("{}", my_uuid.urn());
// # Ok(())
// # }
// ```
//
// Create a new random (V4) UUID and print it out in hexadecimal form:
//
// ```rust
// // Note that this requires the `v4` feature enabled in the uuid crate.
// # use uuid::Uuid;
// # fn main() {
// # #[cfg(feature = "v4")] {
// let my_uuid = Uuid::new_v4();
//
// println!("{}", my_uuid);
// # }
// # }
// ```
//
// # Formatting
//
// A UUID can be formatted in one of a few ways:
//
// * [`simple`](#method.simple): `a1a2a3a4b1b2c1c2d1d2d3d4d5d6d7d8`.
// * [`hyphenated`](#method.hyphenated):
//   `a1a2a3a4-b1b2-c1c2-d1d2-d3d4d5d6d7d8`.
// * [`urn`](#method.urn): `urn:uuid:A1A2A3A4-B1B2-C1C2-D1D2-D3D4D5D6D7D8`.
// * [`braced`](#method.braced): `{a1a2a3a4-b1b2-c1c2-d1d2-d3d4d5d6d7d8}`.
//
// The default representation when formatting a UUID with `Display` is
// hyphenated:
//
// ```rust
// # use uuid::Uuid;
// # fn main() -> Result<(), uuid::Error> {
// let my_uuid = Uuid::parse_str("a1a2a3a4b1b2c1c2d1d2d3d4d5d6d7d8")?;
//
// assert_eq!(
//     "a1a2a3a4-b1b2-c1c2-d1d2-d3d4d5d6d7d8",
//     my_uuid.to_string(),
// );
// # Ok(())
// # }
// ```
//
// Other formats can be specified using adapter methods on the UUID:
//
// ```rust
// # use uuid::Uuid;
// # fn main() -> Result<(), uuid::Error> {
// let my_uuid = Uuid::parse_str("a1a2a3a4b1b2c1c2d1d2d3d4d5d6d7d8")?;
//
// assert_eq!(
//     "urn:uuid:a1a2a3a4-b1b2-c1c2-d1d2-d3d4d5d6d7d8",
//     my_uuid.urn().to_string(),
// );
// # Ok(())
// # }
// ```
//
// # Endianness
//
// The specification for UUIDs encodes the integer fields that make up the
// value in big-endian order. This crate assumes integer inputs are already in
// the correct order by default, regardless of the endianness of the
// environment. Most methods that accept integers have a `_le` variant (such as
// `from_fields_le`) that assumes any integer values will need to have their
// bytes flipped, regardless of the endianness of the environment.
//
// Most users won't need to worry about endianness unless they need to operate
// on individual fields (such as when converting between Microsoft GUIDs). The
// important things to remember are:
//
// - The endianness is in terms of the fields of the UUID, not the environment.
// - The endianness is assumed to be big-endian when there's no `_le` suffix
//   somewhere.
// - Byte-flipping in `_le` methods applies to each integer.
// - Endianness roundtrips, so if you create a UUID with `from_fields_le`
//   you'll get the same values back out with `to_fields_le`.
//
// # ABI
//
// The `Uuid` type is always guaranteed to be have the same ABI as [`Bytes`].
pub struct Uuid {
mut:
	bytes [16]u8
}

// UUID namespace for Domain Name System (DNS).
pub const namespace_dns = Uuid{
	bytes: [u8(0x6b), 0xa7, 0xb8, 0x10, 0x9d, 0xad, 0x11, 0xd1, 0x80, 0xb4, 0x00, 0xc0, 0x4f, 0xd4,
		0x30, 0xc8]!
}
// UUID namespace for ISO Object Identifiers (OIDs).
pub const namespace_oid = Uuid{
	bytes: [u8(0x6b), 0xa7, 0xb8, 0x12, 0x9d, 0xad, 0x11, 0xd1, 0x80, 0xb4, 0x00, 0xc0, 0x4f, 0xd4,
		0x30, 0xc8]!
}
// UUID namespace for Uniform Resource Locators (URLs).
pub const namespace_url = Uuid{
	bytes: [u8(0x6b), 0xa7, 0xb8, 0x11, 0x9d, 0xad, 0x11, 0xd1, 0x80, 0xb4, 0x00, 0xc0, 0x4f, 0xd4,
		0x30, 0xc8]!
}
// UUID namespace for X.500 Distinguished Names (DNs).
pub const namespace_x500 = Uuid{
	bytes: [u8(0x6b), 0xa7, 0xb8, 0x14, 0x9d, 0xad, 0x11, 0xd1, 0x80, 0xb4, 0x00, 0xc0, 0x4f, 0xd4,
		0x30, 0xc8]!
}

// Returns the variant of the UUID structure.
//
// This determines the interpretation of the structure of the UUID.
// This method simply reads the value of the variant byte. It doesn't
// validate the rest of the UUID as conforming to that variant.
//
// # Examples
//
// Basic usage:
//
// ```rust
// # use uuid::{Uuid, Variant};
// # fn main() -> Result<(), uuid::Error> {
// let my_uuid = Uuid::parse_str("02f09a3f-1624-3b1d-8409-44eff7708208")?;
//
// assert_eq!(Variant::RFC4122, my_uuid.get_variant());
// # Ok(())
// # }
// ```
//
// # References
//
// * [Variant Field in RFC 9562](https://www.ietf.org/rfc/rfc9562.html#section-4.1)
pub fn (value Uuid) get_variant() Variant {
	x := value.bytes[8]
	if x & 0x80 == 0x00 { return .ncs }
	if x & 0xc0 == 0x80 { return .rfc4122 }
	if x & 0xe0 == 0xc0 { return .microsoft }
	if x & 0xe0 == 0xe0 { return .future }
	// The above match arms are actually exhaustive. Rust returns Future here
	// because unreachable!() is unavailable in a const fn.
	return .future
}

// Returns the version number of the UUID.
//
// This represents the algorithm used to generate the value.
// This method is the future-proof alternative to [`Uuid::get_version`].
//
// # Examples
//
// Basic usage:
//
// ```rust
// # use uuid::Uuid;
// # fn main() -> Result<(), uuid::Error> {
// let my_uuid = Uuid::parse_str("02f09a3f-1624-3b1d-8409-44eff7708208")?;
//
// assert_eq!(3, my_uuid.get_version_num());
// # Ok(())
// # }
// ```
//
// # References
//
// * [Version Field in RFC 9562](https://www.ietf.org/rfc/rfc9562.html#section-4.2)
pub fn (value Uuid) get_version_num() int {
	return int(value.bytes[6] >> 4)
}

// Returns the version of the UUID.
//
// This represents the algorithm used to generate the value.
// If the version field doesn't contain a recognized version then `None`
// is returned. If you're trying to read the version for a future extension
// you can also use [`Uuid::get_version_num`] to unconditionally return a
// number. Future extensions may start to return `Some` once they're
// standardized and supported.
//
// # Examples
//
// Basic usage:
//
// ```rust
// # use uuid::{Uuid, Version};
// # fn main() -> Result<(), uuid::Error> {
// let my_uuid = Uuid::parse_str("02f09a3f-1624-3b1d-8409-44eff7708208")?;
//
// assert_eq!(Some(Version::Md5), my_uuid.get_version());
// # Ok(())
// # }
// ```
//
// # References
//
// * [Version Field in RFC 9562](https://www.ietf.org/rfc/rfc9562.html#section-4.2)
pub fn (value Uuid) get_version() ?Version {
	return match value.get_version_num() {
		0 {
			if value.is_nil() { ?Version(.nil) } else { none }
		}
		1 { Version.mac }
		2 { Version.dce }
		3 { Version.md5 }
		4 { Version.random }
		5 { Version.sha1 }
		6 { Version.sort_mac }
		7 { Version.sort_rand }
		8 { Version.custom }
		0xf { Version.max }
		else { none }
	}
}

// Returns the four field values of the UUID.
//
// These values can be passed to the [`Uuid::from_fields`] method to get
// the original `Uuid` back.
//
// * The first field value represents the first group of (eight) hex
//   digits, taken as a big-endian `u32` value.  For V1 UUIDs, this field
//   represents the low 32 bits of the timestamp.
// * The second field value represents the second group of (four) hex
//   digits, taken as a big-endian `u16` value.  For V1 UUIDs, this field
//   represents the middle 16 bits of the timestamp.
// * The third field value represents the third group of (four) hex digits,
//   taken as a big-endian `u16` value.  The 4 most significant bits give
//   the UUID version, and for V1 UUIDs, the last 12 bits represent the
//   high 12 bits of the timestamp.
// * The last field value represents the last two groups of four and twelve
//   hex digits, taken in order.  The first 1-3 bits of this indicate the
//   UUID variant, and for V1 UUIDs, the next 13-15 bits indicate the clock
//   sequence and the last 48 bits indicate the node ID.
//
// # Examples
//
// ```rust
// # use uuid::Uuid;
// # fn main() -> Result<(), uuid::Error> {
// let uuid = Uuid::nil();
//
// assert_eq!(uuid.as_fields(), (0, 0, 0, &[0u8; 8]));
//
// let uuid = Uuid::parse_str("a1a2a3a4-b1b2-c1c2-d1d2-d3d4d5d6d7d8")?;
//
// assert_eq!(
//     uuid.as_fields(),
//     (
//         0xa1a2a3a4,
//         0xb1b2,
//         0xc1c2,
//         &[0xd1, 0xd2, 0xd3, 0xd4, 0xd5, 0xd6, 0xd7, 0xd8],
//     )
// );
// # Ok(())
// # }
// ```
pub fn (value Uuid) as_fields() (u32, u16, u16, [8]u8) {
	bytes := value.bytes
	d1 := u32(bytes[0]) << 24 | u32(bytes[1]) << 16 | u32(bytes[2]) << 8 | u32(bytes[3])
	d2 := u16(bytes[4]) << 8 | u16(bytes[5])
	d3 := u16(bytes[6]) << 8 | u16(bytes[7])
	// The borrowed fixed slice is returned as an allocation-free Copy array in V.
	d4 := [bytes[8], bytes[9], bytes[10], bytes[11], bytes[12], bytes[13], bytes[14], bytes[15]]!
	return d1, d2, d3, d4
}

// Returns the four field values of the UUID in little-endian order.
//
// The bytes in the returned integer fields will be converted from
// big-endian order. This is based on the endianness of the UUID,
// rather than the target environment so bytes will be flipped on both
// big and little endian machines.
//
// # Examples
//
// ```rust
// use uuid::Uuid;
//
// # fn main() -> Result<(), uuid::Error> {
// let uuid = Uuid::parse_str("a1a2a3a4-b1b2-c1c2-d1d2-d3d4d5d6d7d8")?;
//
// assert_eq!(
//     uuid.to_fields_le(),
//     (
//         0xa4a3a2a1,
//         0xb2b1,
//         0xc2c1,
//         &[0xd1, 0xd2, 0xd3, 0xd4, 0xd5, 0xd6, 0xd7, 0xd8],
//     )
// );
// # Ok(())
// # }
// ```
pub fn (value Uuid) to_fields_le() (u32, u16, u16, [8]u8) {
	bytes := value.bytes
	d1 := u32(bytes[0]) | u32(bytes[1]) << 8 | u32(bytes[2]) << 16 | u32(bytes[3]) << 24
	d2 := u16(bytes[4]) | u16(bytes[5]) << 8
	d3 := u16(bytes[6]) | u16(bytes[7]) << 8
	d4 := [bytes[8], bytes[9], bytes[10], bytes[11], bytes[12], bytes[13], bytes[14], bytes[15]]!
	return d1, d2, d3, d4
}

// Returns a 128bit value containing the value.
//
// The bytes in the UUID will be packed directly into a `u128`.
//
// # Examples
//
// ```rust
// # use uuid::Uuid;
// # fn main() -> Result<(), uuid::Error> {
// let uuid = Uuid::parse_str("a1a2a3a4-b1b2-c1c2-d1d2-d3d4d5d6d7d8")?;
//
// assert_eq!(
//     uuid.as_u128(),
//     0xa1a2a3a4b1b2c1c2d1d2d3d4d5d6d7d8,
// );
// # Ok(())
// # }
// ```
pub fn (value Uuid) as_u128() unsigned.Uint128 {
	return unsigned.uint128_new(binary.big_endian_u64(value.bytes[8..]), binary.big_endian_u64(value.bytes[..8]))
}

// Returns a 128bit little-endian value containing the value.
//
// The bytes in the `u128` will be flipped to convert into big-endian
// order. This is based on the endianness of the UUID, rather than the
// target environment so bytes will be flipped on both big and little
// endian machines.
//
// Note that this will produce a different result than
// [`Uuid::to_fields_le`], because the entire UUID is reversed, rather
// than reversing the individual fields in-place.
//
// # Examples
//
// ```rust
// # use uuid::Uuid;
// # fn main() -> Result<(), uuid::Error> {
// let uuid = Uuid::parse_str("a1a2a3a4-b1b2-c1c2-d1d2-d3d4d5d6d7d8")?;
//
// assert_eq!(
//     uuid.to_u128_le(),
//     0xd8d7d6d5d4d3d2d1c2c1b2b1a4a3a2a1,
// );
// # Ok(())
// # }
// ```
pub fn (value Uuid) to_u128_le() unsigned.Uint128 {
	return unsigned.uint128_new(binary.little_endian_u64(value.bytes[..8]), binary.little_endian_u64(value.bytes[8..]))
}

// Returns two 64bit values containing the value.
//
// The bytes in the UUID will be split into two `u64`.
// The first u64 represents the 64 most significant bits,
// the second one represents the 64 least significant.
//
// # Examples
//
// ```rust
// # use uuid::Uuid;
// # fn main() -> Result<(), uuid::Error> {
// let uuid = Uuid::parse_str("a1a2a3a4-b1b2-c1c2-d1d2-d3d4d5d6d7d8")?;
// assert_eq!(
//     uuid.as_u64_pair(),
//     (0xa1a2a3a4b1b2c1c2, 0xd1d2d3d4d5d6d7d8),
// );
// # Ok(())
// # }
// ```
pub fn (value Uuid) as_u64_pair() (u64, u64) {
	packed := value.as_u128()
	return packed.hi, packed.lo
}

// V returns this fixed array by Copy; no owning heap allocation or clone is made.
// Returns a slice of 16 octets containing the value.
//
// This method borrows the underlying byte value of the UUID.
//
// # Examples
//
// ```rust
// # use uuid::Uuid;
// let bytes1 = [
//     0xa1, 0xa2, 0xa3, 0xa4,
//     0xb1, 0xb2,
//     0xc1, 0xc2,
//     0xd1, 0xd2, 0xd3, 0xd4, 0xd5, 0xd6, 0xd7, 0xd8,
// ];
// let uuid1 = Uuid::from_bytes_ref(&bytes1);
//
// let bytes2 = uuid1.as_bytes();
// let uuid2 = Uuid::from_bytes_ref(bytes2);
//
// assert_eq!(uuid1, uuid2);
//
// assert!(std::ptr::eq(
//     uuid2 as *const Uuid as *const u8,
//     &bytes1 as *const [u8; 16] as *const u8,
// ));
// ```
pub fn (value Uuid) as_bytes() [16]u8 {
	return value.bytes
}

// Consumes self and returns the underlying byte value of the UUID.
//
// # Examples
//
// ```rust
// # use uuid::Uuid;
// let bytes = [
//     0xa1, 0xa2, 0xa3, 0xa4,
//     0xb1, 0xb2,
//     0xc1, 0xc2,
//     0xd1, 0xd2, 0xd3, 0xd4, 0xd5, 0xd6, 0xd7, 0xd8,
// ];
// let uuid = Uuid::from_bytes(bytes);
// assert_eq!(bytes, uuid.into_bytes());
// ```
pub fn (value Uuid) into_bytes() [16]u8 {
	return value.bytes
}

// Returns the bytes of the UUID in little-endian order.
//
// The bytes for each field will be flipped to convert into little-endian order.
// This is based on the endianness of the UUID, rather than the target environment
// so bytes will be flipped on both big and little endian machines.
//
// Note that ordering is applied to each _field_, rather than to the bytes as a whole.
// This ordering is compatible with Microsoft's mixed endian GUID format.
//
// # Examples
//
// ```rust
// use uuid::Uuid;
//
// # fn main() -> Result<(), uuid::Error> {
// let uuid = Uuid::parse_str("a1a2a3a4-b1b2-c1c2-d1d2-d3d4d5d6d7d8")?;
//
// assert_eq!(
//     uuid.to_bytes_le(),
//     ([
//         0xa4, 0xa3, 0xa2, 0xa1, 0xb2, 0xb1, 0xc2, 0xc1, 0xd1, 0xd2,
//         0xd3, 0xd4, 0xd5, 0xd6, 0xd7, 0xd8
//     ])
// );
// # Ok(())
// # }
// ```
pub fn (value Uuid) to_bytes_le() [16]u8 {
	b := value.bytes
	return [b[3], b[2], b[1], b[0], b[5], b[4], b[7], b[6], b[8], b[9], b[10], b[11], b[12], b[13],
		b[14], b[15]]!
}

// Tests if the UUID is nil (all zeros).
pub fn (value Uuid) is_nil() bool {
	return value.as_u128() == unsigned.uint128_zero
}

// Tests if the UUID is max (all ones).
pub fn (value Uuid) is_max() bool {
	return value.as_u128() == unsigned.uint128_max
}

// A buffer that can be used for `encode_...` calls, that is
// guaranteed to be long enough for any of the format adapters.
//
// # Examples
//
// ```rust
// # use uuid::Uuid;
// let uuid = Uuid::nil();
//
// assert_eq!(
//     uuid.simple().encode_lower(&mut Uuid::encode_buffer()),
//     "00000000000000000000000000000000"
// );
//
// assert_eq!(
//     uuid.hyphenated()
//         .encode_lower(&mut Uuid::encode_buffer()),
//     "00000000-0000-0000-0000-000000000000"
// );
//
// assert_eq!(
//     uuid.urn().encode_lower(&mut Uuid::encode_buffer()),
//     "urn:uuid:00000000-0000-0000-0000-000000000000"
// );
// ```
pub fn Uuid.encode_buffer() [45]u8 {
	return [45]u8{}
}

// If the UUID is the correct version (v1, v6, or v7) this will return
// the timestamp in a version-agnostic [`Timestamp`]. For other versions
// this will return `None`.
//
// # Roundtripping
//
// This method is unlikely to roundtrip a timestamp in a UUID due to the way
// UUIDs encode timestamps. The timestamp returned from this method will be truncated to
// 100ns precision for version 1 and 6 UUIDs, and to millisecond precision for version 7 UUIDs.
pub fn (value Uuid) get_timestamp() ?Timestamp {
	version := value.get_version() or { return none }
	match version {
		.mac {
			ticks, counter := decode_gregorian_timestamp(value)
			return Timestamp.from_gregorian(ticks, counter)
		}
		.sort_mac {
			ticks, counter := decode_sorted_gregorian_timestamp(value)
			return Timestamp.from_gregorian(ticks, counter)
		}
		.sort_rand {
			millis := decode_unix_timestamp_millis(value)
			seconds := millis / 1000
			nanos := u32((millis % 1000) * 1_000_000)
			return Timestamp.from_unix_time(seconds, nanos, unsigned.uint128_zero, 0)
		}
		else { return none }
	}
}

// If the UUID is the correct version (v1, or v6) this will return the
// node value as a 6-byte array. For other versions this will return `None`.
pub fn (value Uuid) get_node_id() ?[6]u8 {
	version := value.get_version() or { return none }
	if version in [.mac, .sort_mac] {
		return [value.bytes[10], value.bytes[11], value.bytes[12], value.bytes[13], value.bytes[14],
			value.bytes[15]]!
	}
	return none
}

pub fn (value Uuid) hash[H](mut state H) {
	bytes := value.bytes[..]
	state.write(&bytes)
}

pub fn Uuid.default() Uuid {
	return Uuid.nil()
}

pub fn (value &Uuid) as_ref() &Uuid {
	return value
}

// Rust's AsRef<[u8]> is another allocation-free fixed-array Copy in V.
pub fn (value Uuid) as_ref_bytes() [16]u8 {
	return value.bytes
}

pub fn (value Uuid) into_vec() []u8 {
	return value.bytes[..].clone()
}

pub fn Uuid.try_from_vec(value []u8) !Uuid {
	return Uuid.from_slice(&value)
}

pub fn (value Uuid) clone() Uuid {
	return value
}

// The source's derived Ord delegates to the byte array's lexicographic Ord.
pub fn (value Uuid) < (other Uuid) bool {
	for index in 0 .. 16 {
		if value.bytes[index] != other.bytes[index] {
			return value.bytes[index] < other.bytes[index]
		}
	}
	return false
}

// Rust's derived Ord/PartialOrd compares the fixed sixteen bytes lexicographically.
pub fn (value Uuid) cmp(other Uuid) int {
	if value < other { return -1 }
	if other < value { return 1 }
	return 0
}

pub fn (value Uuid) partial_cmp(other Uuid) ?int { return value.cmp(other) }

pub fn (value Version) clone() Version { return value }

pub fn (value Variant) clone() Variant { return value }
