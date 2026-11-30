module uuid

import math.unsigned

// Source: uuid 1.20.0 src/v7.rs::tests.
fn test_v7_new() {
	ts := u64(1645557742000)
	seconds := ts / 1000
	nanos := u32((ts % 1000) * 1_000_000)
	mut context := NoContext{}
	value := Uuid.new_v7(Timestamp.from_unix(mut context, seconds, nanos))
	text := value.hyphenated().str()
	assert value.get_version() or { panic('version') } == Version.sort_rand
	assert value.get_variant() == Variant.rfc4122
	assert value.hyphenated().str().starts_with('017f22e2-79b0-7')
	// Ensure parsing the same UUID produces the same timestamp.
	parsed := Uuid.parse_str(&text) or { panic(err) }
	assert value == parsed
}

fn test_v7_now() {
	value := Uuid.now_v7()
	assert value.get_version() or { panic('version') } == Version.sort_rand
	assert value.get_variant() == Variant.rfc4122
}

fn test_v7_sorting() {
	time1 := u64(1_496_854_535)
	fraction1 := u32(812_000_000)
	time2 := time1 + 4000
	fraction2 := fraction1
	mut context := NoContext{}
	uuid1 := Uuid.new_v7(Timestamp.from_unix(mut context, time1, fraction1))
	uuid2 := Uuid.new_v7(Timestamp.from_unix(mut context, time2, fraction2))
	// Uuid's derived ordering compares its fixed bytes lexicographically.
	assert uuid1 < uuid2
	assert uuid1.str() < uuid2.str()
}

fn test_v7_new_timestamp_roundtrip() {
	seconds := u64(1_496_854_535)
	nanos := u32(812_000_000)
	mut context := NoContext{}
	timestamp := Timestamp.from_unix(mut context, seconds, nanos)
	value := Uuid.new_v7(timestamp)
	decoded := value.get_timestamp() or { panic('timestamp') }
	expected_seconds, expected_nanos := timestamp.to_unix()
	actual_seconds, actual_nanos := decoded.to_unix()
	assert expected_seconds == actual_seconds
	assert expected_nanos == actual_nanos
}

struct MaxContext {}

fn (mut context MaxContext) generate_sequence(seconds u64, nanos u32) unsigned.Uint128 {
	return unsigned.uint128_max
}

fn (mut context MaxContext) generate_timestamp_sequence(seconds u64, nanos u32) (unsigned.Uint128, u64, u32) {
	// ClockSequence's source default delegates to generate_sequence.
	return context.generate_sequence(seconds, nanos), seconds, nanos
}

fn (context MaxContext) usable_bits() int { return 128 }

fn test_v7_new_max_context() {
	seconds := u64(1_496_854_535)
	nanos := u32(812_000_000)
	// Ensure we do not overflow here.
	mut context := MaxContext{}
	timestamp := Timestamp.from_unix(mut context, seconds, nanos)
	value := Uuid.new_v7(timestamp)
	assert value.get_version() or { panic('version') } == Version.sort_rand
	assert value.get_variant() == Variant.rfc4122
	decoded := value.get_timestamp() or { panic('timestamp') }
	expected_seconds, expected_nanos := timestamp.to_unix()
	actual_seconds, actual_nanos := decoded.to_unix()
	assert expected_seconds == actual_seconds
	assert expected_nanos == actual_nanos
}
