module uuid

import math.unsigned
import time

// Source: uuid 1.20.0 timestamp.rs::tests and ::test_conversion.
fn test_gregorian_unix_does_not_panic() {
	// Ensure timestamp conversions never panic.
	unix_to_gregorian_ticks(~u64(0), 0)
	unix_to_gregorian_ticks(0, ~u32(0))
	unix_to_gregorian_ticks(~u64(0), ~u32(0))
	gregorian_to_unix(~u64(0))
}

fn test_to_gregorian_truncates_to_usable_bits() {
	timestamp := Timestamp.from_gregorian(123, ~u16(0))
	ticks, counter := timestamp.to_gregorian()
	assert ticks == 123
	assert counter == ~u16(0) >> 2
}

// Components of an arbitrary timestamp with non-zero nanoseconds.
const known_seconds = u64(1_501_520_400)
const known_nanos = u32(1_000)

fn known_system_time() time.Time {
	return time.unix_nanosecond(i64(known_seconds), int(known_nanos))
}

fn known_timestamp() Timestamp {
	return Timestamp.from_unix_time(known_seconds, known_nanos, unsigned.uint128_zero, 0)
}

fn test_to_system_time() {
	value := known_timestamp().into_system_time()
	assert known_system_time() == value
}

fn test_from_system_time() {
	value := Timestamp.try_from_system_time(known_system_time()) or { panic(err) }
	assert known_timestamp() == value
}

fn test_from_system_time_before_epoch() {
	before_epoch := time.unix_nanosecond(0, -1_000)
	Timestamp.try_from_system_time(before_epoch) or { return }
	panic('Timestamp should not be created from before epoch')
}

fn test_system_time_duration_normalizes_full_u32_nanoseconds() {
	// Source conversion constructs Duration::new before adding to UNIX_EPOCH.
	value := Timestamp.from_unix_time(known_seconds, ~u32(0), unsigned.uint128_zero, 0).into_system_time()
	assert value.unix() == i64(known_seconds) + 4
	assert value.nanosecond == 294_967_295
}
