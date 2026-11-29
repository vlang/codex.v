module uuid

import math.unsigned

// Source: uuid 1.20.0 src/v4.rs.
// Creates a random UUID.
//
// This uses the [`getrandom`] crate to utilise the operating system's RNG
// as the source of random numbers. If you'd like to use a custom
// generator, don't use this method: generate random bytes using your
// custom generator and pass them to the
// [`uuid::Builder::from_random_bytes`][from_random_bytes] function
// instead.
//
// Note that usage of this method requires the `v4` feature of this crate
// to be enabled.
//
// # Examples
//
// Basic usage:
//
// ```rust
// # use uuid::{Uuid, Version};
// let uuid = Uuid::new_v4();
//
// assert_eq!(Some(Version::Random), uuid.get_version());
// ```
//
// # References
//
// * [UUID Version 4 in RFC 9562](https://www.ietf.org/rfc/rfc9562.html#section-5.4)
//
// [`getrandom`]: https://crates.io/crates/getrandom
// [from_random_bytes]: struct.Builder.html#method.from_random_bytes
pub fn Uuid.new_v4() Uuid {
	// This is an optimized method for generating random UUIDs that just masks
	// out the bits for the version and variant and sets them both together.
	return Uuid.from_u128(rng_u128().and(unsigned.uint128_new(0xbfffffffffffffff, 0xffffffffffff4fff)).or_(unsigned.uint128_new(0x8000000000000000, 0x4000)))
}
