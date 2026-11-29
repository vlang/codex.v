module codex_utils_elapsed

import std_time

// Checks for the V mapping of Rust's Copy Duration and u128-to-i64 cast.
fn test_duration_retains_copy_semantics_and_truncates_submillisecond_values() {
	duration := std_time.Duration.new(75, 999_999)
	first := format_duration(duration)
	second := format_duration(duration)
	assert first == '1m 15s'
	assert second == first
	assert duration == std_time.Duration.new(75, 999_999)
	assert format_duration(std_time.Duration.from_nanos(999_999)) == '0ms'
}

fn test_u128_millis_cast_keeps_low_signed_64_bits() {
	assert format_duration(std_time.duration_max) == '-1ms'
	assert format_duration(std_time.Duration.from_millis(u64(9_223_372_036_854_775_808))) == '-9223372036854775808ms'
	assert format_duration(std_time.Duration.from_secs(u64(18_446_744_073_709_552))) == '384ms'
}

fn test_exact_halfway_seconds_round_to_even() {
	assert format_duration(std_time.Duration.from_millis(1_125)) == '1.12s'
	assert format_duration(std_time.Duration.from_millis(1_625)) == '1.62s'
	assert format_duration(std_time.Duration.from_millis(1_375)) == '1.38s'
	assert format_duration(std_time.Duration.from_millis(1_875)) == '1.88s'
}
