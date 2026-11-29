module uuid

import math.unsigned

// Source: uuid 1.20.0 src/v7.rs.
// Create a new version 7 UUID using the current time value.
//
// This method is a convenient alternative to [`Uuid::new_v7`] that uses the current system time
// as the source timestamp. All UUIDs generated through this method by the same process are
// guaranteed to be ordered by their creation.
pub fn Uuid.now_v7() Uuid {
	mut context := shared_context_v7()
	return Uuid.new_v7(Timestamp.now(mut context))
}

// Create a new version 7 UUID using a time value and random bytes.
//
// When the `std` feature is enabled, you can also use [`Uuid::now_v7`].
//
// Note that usage of this method requires the `v7` feature of this crate
// to be enabled.
//
// Also see [`Uuid::now_v7`] for a convenient way to generate version 7
// UUIDs using the current system time.
//
// # Examples
//
// A v7 UUID can be created from a unix [`Timestamp`] plus a 128 bit
// random number. When supplied as such, the data will be combined
// to ensure uniqueness and sortability at millisecond granularity.
//
// ```rust
// # use uuid::{Uuid, Timestamp, NoContext};
// let ts = Timestamp::from_unix(NoContext, 1497624119, 1234);
//
// let uuid = Uuid::new_v7(ts);
//
// assert!(
//     uuid.hyphenated().to_string().starts_with("015cb15a-86d8-7")
// );
// ```
//
// A v7 UUID can also be created with a counter to ensure batches of
// UUIDs created together remain sortable:
//
// ```rust
// # use uuid::{Uuid, Timestamp, ContextV7};
// let context = ContextV7::new();
// let uuid1 = Uuid::new_v7(Timestamp::from_unix(&context, 1497624119, 1234));
// let uuid2 = Uuid::new_v7(Timestamp::from_unix(&context, 1497624119, 1234));
//
// assert!(uuid1 < uuid2);
// ```
//
// # References
//
// * [UUID Version 7 in RFC 9562](https://www.ietf.org/rfc/rfc9562.html#section-5.7)
pub fn Uuid.new_v7(timestamp Timestamp) Uuid {
	seconds, nanos := timestamp.to_unix()
	millis := saturating_add_u64(seconds * 1000, u64(nanos) / 1_000_000)
	mut counter_and_random := rng_u128()
	initial_counter, bits := timestamp.counter()
	mut counter := initial_counter
	assert bits <= 128
	mut counter_bits := u32(bits)
	// If the counter intersects the variant field, shift around it so none of
	// the intersecting counter bits are lost.
	if counter_bits > 12 {
		mask := unsigned.uint128_max.lsh(counter_bits - 12)
		counter = counter.and(mask.not()).or_(counter.and(mask).lsh(2))
		counter_bits += 2
	}
	// Rust's overflowing shifts mask the shift amount by 127. The source can
	// reach 130 bits after moving a maximum-width counter around the variant.
	counter_and_random = counter_and_random.and(unsigned.uint128_max.rsh(counter_bits % 128))
	shift := if counter_bits > 128 { u32(0) } else { u32(128) - counter_bits }
	counter_and_random = counter_and_random.or_(counter.lsh(shift % 128))
	bytes := u128_to_be_bytes(counter_and_random)
	first_ten := [bytes[0], bytes[1], bytes[2], bytes[3], bytes[4], bytes[5], bytes[6], bytes[7],
		bytes[8], bytes[9]]!
	return Builder.from_unix_timestamp_millis(millis, &first_ten).into_uuid()
}
