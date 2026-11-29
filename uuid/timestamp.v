module uuid

import math.bits
import math.unsigned
import time

// Source: uuid 1.20.0 src/timestamp.rs. Timestamp encodings, ClockSequence,
// NoContext and the native SystemTime boundary used by the std/v7 feature path.
// The number of 100 nanosecond ticks between the RFC 9562 epoch
// (1582-10-15 00:00:00) and the Unix epoch (1970-01-01 00:00:00).
pub const uuid_ticks_between_epochs = u64(0x01b21dd213814000)

// A timestamp that can be encoded into a UUID. Versions 1 and 6 use 100ns
// Gregorian ticks; version 7 uses milliseconds since the Unix epoch.
// A timestamp that can be encoded into a UUID.
//
// This type abstracts the specific encoding, so versions 1, 6, and 7
// UUIDs can both be supported through the same type, even
// though they have a different representation of a timestamp.
//
// # References
//
// * [Timestamp Considerations in RFC 9562](https://www.ietf.org/rfc/rfc9562.html#section-6.1)
// * [UUID Generator States in RFC 9562](https://www.ietf.org/rfc/rfc9562.html#section-6.3)
pub struct Timestamp {
	seconds             u64
	subsec_nanos        u32
	counter_value       unsigned.Uint128
	usable_counter_bits u8
}

// V normalizes ClockSequence::Output to the Copy Uint128 that Timestamp stores.
// Rust's Cell-backed shared methods use a mutable borrow in V. NoContext still
// returns zero; ContextV7 still exposes exactly 42 usable bits.
// A counter that can be used by versions 1 and 6 UUIDs to support
// the uniqueness of timestamps.
//
// # References
//
// * [UUID Version 1 in RFC 9562](https://www.ietf.org/rfc/rfc9562.html#section-5.1)
// * [UUID Version 6 in RFC 9562](https://www.ietf.org/rfc/rfc9562.html#section-5.6)
// * [UUID Generator States in RFC 9562](https://www.ietf.org/rfc/rfc9562.html#section-6.3)
pub interface ClockSequence {
	// The usable bits from the least significant bit of a generated counter.
	// This must not exceed 128 and must remain constant between calls.
	usable_bits() int
	// Get the next sequence value whenever a Timestamp is constructed.
	// Bits beyond usable_bits must be unset.
mut:
	generate_sequence(seconds u64, subsec_nanos u32) unsigned.Uint128
	// Get the next sequence value and potentially adjust the timestamp.
	// Prefer this method over generate_sequence; excess bits must be unset.
	// V has no trait default implementations, so each translated context
	// spells out the source's default or its explicit override.
	generate_timestamp_sequence(seconds u64, subsec_nanos u32) (unsigned.Uint128, u64, u32)
}

// Get a timestamp representing the current system time and up to a 128-bit counter.
//
// This method defers to the standard library's `SystemTime` type.
pub fn Timestamp.now[C](mut context C) Timestamp {
	seconds, nanos := timestamp_now()
	counter, adjusted_seconds, adjusted_nanos := context.generate_timestamp_sequence(seconds, nanos)
	return Timestamp{ seconds: adjusted_seconds, subsec_nanos: adjusted_nanos, counter_value: counter, usable_counter_bits: u8(context.usable_bits()) }
}

// Construct a `Timestamp` from the number of 100 nanosecond ticks since 00:00:00.00,
// 15 October 1582 (the date of Gregorian reform to the Christian calendar) and a 14-bit
// counter, as used in versions 1 and 6 UUIDs.
//
// # Overflow
//
// If conversion from RFC 9562 ticks to the internal timestamp format would overflow
// it will wrap.
pub fn Timestamp.from_gregorian(ticks u64, counter u16) Timestamp {
	seconds, nanos := gregorian_to_unix(ticks)
	return Timestamp{ seconds: seconds, subsec_nanos: nanos, counter_value: unsigned.uint128_from_64(counter), usable_counter_bits: 14 }
}

// Construct a `Timestamp` from a Unix timestamp and up to a 128-bit counter, as used in version 7 UUIDs.
pub fn Timestamp.from_unix_time(seconds u64, nanos u32, counter unsigned.Uint128, usable_counter_bits u8) Timestamp {
	return Timestamp{ seconds: seconds, subsec_nanos: nanos, counter_value: counter, usable_counter_bits: usable_counter_bits }
}

// Construct a `Timestamp` from a Unix timestamp and up to a 128-bit counter, as used in version 7 UUIDs.
pub fn Timestamp.from_unix[C](mut context C, seconds u64, nanos u32) Timestamp {
	counter, adjusted_seconds, adjusted_nanos := context.generate_timestamp_sequence(seconds, nanos)
	return Timestamp{ seconds: adjusted_seconds, subsec_nanos: adjusted_nanos, counter_value: counter, usable_counter_bits: u8(context.usable_bits()) }
}

// Get the value of the timestamp as the number of 100 nanosecond ticks since 00:00:00.00,
// 15 October 1582 and a 14-bit counter, as used in versions 1 and 6 UUIDs.
//
// # Overflow
//
// If conversion from the internal timestamp format to ticks would overflow
// then it will wrap.
//
// If the internal counter is wider than 14 bits then it will be truncated to 14 bits.
pub fn (timestamp Timestamp) to_gregorian() (u64, u16) {
	return unix_to_gregorian_ticks(timestamp.seconds, timestamp.subsec_nanos), u16(timestamp.counter_value.lo) & 0x3fff
}

// Not public: the usable counter bits are lost in a v7 UUID and cannot be recovered.
fn (timestamp Timestamp) counter() (unsigned.Uint128, u8) {
	return timestamp.counter_value, timestamp.usable_counter_bits
}

// Get the value of the timestamp as a Unix timestamp, as used in version 7 UUIDs.
pub fn (timestamp Timestamp) to_unix() (u64, u32) {
	return timestamp.seconds, timestamp.subsec_nanos
}

fn unix_to_gregorian_ticks(seconds u64, nanos u32) u64 {
	// V unsigned arithmetic supplies the source's wrapping operations.
	return uuid_ticks_between_epochs + seconds * 10_000_000 + u64(nanos) / 100
}

fn gregorian_to_unix(ticks u64) (u64, u32) {
	return (ticks - uuid_ticks_between_epochs) / 10_000_000, u32((ticks - uuid_ticks_between_epochs) % 10_000_000) * 100
}

pub fn Timestamp.from_rfc4122(ticks u64, counter u16) Timestamp {
	return Timestamp.from_gregorian(ticks, counter)
}

pub fn (timestamp Timestamp) to_rfc4122() (u64, u16) {
	return timestamp.to_gregorian()
}

pub fn (timestamp Timestamp) to_unix_nanos() u32 {
	panic('`Timestamp::to_unix_nanos()` is deprecated and will be removed: use `Timestamp::to_unix()`')
}

pub fn Timestamp.try_from_system_time(value time.Time) !Timestamp {
	if value.unix() < 0 {
		return Error{ kind: .invalid_system_time, detail: 'unable to convert the system tie into a Unix timestamp' }
	}
	return Timestamp.from_unix_time(u64(value.unix()), u32(value.nanosecond), unsigned.uint128_zero, 0)
}

pub fn (timestamp Timestamp) into_system_time() time.Time {
	seconds, nanos := timestamp.to_unix()
	// Duration::new carries excess nanoseconds into seconds with checked_add
	// before SystemTime adds the duration. Normalize before V's u32-to-int
	// nanosecond boundary so the upper half of u32 does not become negative.
	// Source: core::time::Duration::new (rust-lang.org/src/core/time.rs.html).
	normalized_seconds, carry := bits.add_64(seconds, u64(nanos / 1_000_000_000), 0)
	if carry != 0 { panic('overflow in Duration::new') }
	normalized_nanos := nanos % 1_000_000_000
	// Rust's checked SystemTime addition also rejects values outside the host
	// signed timestamp range; V's Time stores Unix seconds as an i64.
	if normalized_seconds > u64(0x7fffffffffffffff) {
		panic('overflow when adding duration to instant')
	}
	return time.unix_nanosecond(i64(normalized_seconds), int(normalized_nanos))
}

fn encode_gregorian_timestamp(ticks u64, counter u16, node_id &[6]u8) Uuid {
	time_low := u32(ticks & 0xffffffff)
	time_mid := u16((ticks >> 32) & 0xffff)
	time_high_and_version := u16((ticks >> 48) & 0x0fff) | (u16(1) << 12)
	d4 := [u8((counter & 0x3f00) >> 8) | 0x80, u8(counter & 0xff), node_id[0], node_id[1], node_id[2],
		node_id[3], node_id[4], node_id[5]]!
	return Uuid.from_fields(time_low, time_mid, time_high_and_version, &d4)
}

fn decode_gregorian_timestamp(value Uuid) (u64, u16) {
	bytes := value.as_bytes()
	ticks := u64(bytes[6] & 0x0f) << 56 | u64(bytes[7]) << 48 | u64(bytes[4]) << 40 |
		u64(bytes[5]) << 32 | u64(bytes[0]) << 24 | u64(bytes[1]) << 16 |
		u64(bytes[2]) << 8 | u64(bytes[3])
	counter := u16(bytes[8] & 0x3f) << 8 | u16(bytes[9])
	return ticks, counter
}

fn encode_sorted_gregorian_timestamp(ticks u64, counter u16, node_id &[6]u8) Uuid {
	time_high := u32((ticks >> 28) & 0xffffffff)
	time_mid := u16((ticks >> 12) & 0xffff)
	time_low_and_version := u16(ticks & 0x0fff) | (u16(6) << 12)
	d4 := [u8((counter & 0x3f00) >> 8) | 0x80, u8(counter & 0xff), node_id[0], node_id[1], node_id[2],
		node_id[3], node_id[4], node_id[5]]!
	return Uuid.from_fields(time_high, time_mid, time_low_and_version, &d4)
}

fn decode_sorted_gregorian_timestamp(value Uuid) (u64, u16) {
	bytes := value.as_bytes()
	ticks := u64(bytes[0]) << 52 | u64(bytes[1]) << 44 | u64(bytes[2]) << 36 |
		u64(bytes[3]) << 28 | u64(bytes[4]) << 20 | u64(bytes[5]) << 12 |
		u64(bytes[6] & 0x0f) << 8 | u64(bytes[7])
	counter := u16(bytes[8] & 0x3f) << 8 | u16(bytes[9])
	return ticks, counter
}

fn encode_unix_timestamp_millis(millis u64, counter_random_bytes &[10]u8) Uuid {
	millis_high := u32((millis >> 16) & 0xffffffff)
	millis_low := u16(millis & 0xffff)
	counter_random_version := (u16(counter_random_bytes[1]) | ((u16(counter_random_bytes[0]) << 8) & 0x0fff)) | (u16(7) << 12)
	d4 := [counter_random_bytes[2] & 0x3f | 0x80, counter_random_bytes[3], counter_random_bytes[4],
		counter_random_bytes[5], counter_random_bytes[6], counter_random_bytes[7],
		counter_random_bytes[8], counter_random_bytes[9]]!
	return Uuid.from_fields(millis_high, millis_low, counter_random_version, &d4)
}

fn decode_unix_timestamp_millis(value Uuid) u64 {
	bytes := value.as_bytes()
	return u64(bytes[0]) << 40 | u64(bytes[1]) << 32 | u64(bytes[2]) << 24 |
		u64(bytes[3]) << 16 | u64(bytes[4]) << 8 | u64(bytes[5])
}

fn timestamp_now() (u64, u32) {
	now := time.now()
	if now.unix() < 0 {
		panic("Getting elapsed time since UNIX_EPOCH. If this fails, we've somehow violated causality")
	}
	return u64(now.unix()), u32(now.nanosecond)
}

// An empty counter that always returns zero. All counter bits in a version 7
// UUID remain random. It does not maintain ordering within a millisecond.
// For v1 or v6 this would leave the counter segment zero and should not be used.
// An empty counter that will always return the value `0`.
//
// This type can be used when constructing version 7 UUIDs. When used to
// construct a version 7 UUID, the entire counter segment of the UUID will be
// filled with a random value. This type does not maintain ordering of UUIDs
// within a millisecond but is efficient.
//
// This type should not be used when constructing version 1 or version 6 UUIDs.
// When used to construct a version 1 or version 6 UUID, the counter
// segment will remain zero.
pub struct NoContext {}

pub fn (mut context NoContext) generate_sequence(seconds u64, nanos u32) unsigned.Uint128 {
	return unsigned.uint128_zero
}

pub fn (mut context NoContext) generate_timestamp_sequence(seconds u64, nanos u32) (unsigned.Uint128, u64, u32) {
	return context.generate_sequence(seconds, nanos), seconds, nanos
}

pub fn (context NoContext) usable_bits() int { return 0 }

// Rust unsigned saturating intrinsics, using V's checked carry/high-word primitives.
fn saturating_add_u64(left u64, right u64) u64 {
	value, carry := bits.add_64(left, right, 0)
	return if carry != 0 { ~u64(0) } else { value }
}

fn saturating_mul_u64(left u64, right u64) u64 {
	hi, lo := bits.mul_64(left, right)
	return if hi != 0 { ~u64(0) } else { lo }
}

fn saturating_add_u128(left unsigned.Uint128, right unsigned.Uint128) unsigned.Uint128 {
	value, carry := unsigned.add_128(left, right, 0)
	return if carry != 0 { unsigned.uint128_max } else { value }
}

fn saturating_mul_u128_u64(left unsigned.Uint128, right u64) unsigned.Uint128 {
	value, overflow := left.overflowing_mul_64(right)
	return if overflow { unsigned.uint128_max } else { value }
}

// Source derives Clone/Copy/Hash for the complete timestamp fields.
pub fn (timestamp Timestamp) clone() Timestamp { return timestamp }

pub fn (timestamp Timestamp) hash[H](mut state H) {
	state.write_u64(timestamp.seconds)
	state.write_u32(timestamp.subsec_nanos)
	state.write_u128(timestamp.counter_value)
	state.write_u8(timestamp.usable_counter_bits)
}

pub fn (timestamp Timestamp) debug_fmt[F](mut formatter F) ! {
	name := 'Timestamp'
	seconds, nanos, counter, bits := 'seconds', 'subsec_nanos', 'counter', 'usable_counter_bits'
	formatter.debug_struct_field4_finish(&name, &seconds, timestamp.seconds, &nanos, timestamp.subsec_nanos,
		&counter, timestamp.counter_value, &bits, timestamp.usable_counter_bits)!
}

pub fn NoContext.default() NoContext { return NoContext{} }

pub fn (context NoContext) clone() NoContext { return context }

pub fn (context NoContext) debug_fmt[F](mut formatter F) ! {
	name := 'NoContext'
	formatter.write_str(&name)!
}
