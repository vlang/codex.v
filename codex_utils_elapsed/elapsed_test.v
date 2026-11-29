module codex_utils_elapsed

import std_time

// Tests translated from codex-rs/utils/elapsed/src/lib.rs at
// 8e694e955ae02ca737230a5468c55d5847074072.

fn test_format_duration_subsecond() {
	// Durations < 1s should be rendered in milliseconds with no decimals.
	dur := std_time.Duration.from_millis(250)
	assert format_duration(dur) == '250ms'

	// Exactly zero should still work.
	dur_zero := std_time.Duration.from_millis(0)
	assert format_duration(dur_zero) == '0ms'
}

fn test_format_duration_seconds() {
	// Durations between 1s (inclusive) and 60s (exclusive) should be
	// printed with 2-decimal-place seconds.
	dur := std_time.Duration.from_millis(1_500) // 1.5s
	assert format_duration(dur) == '1.50s'

	// 59.999s rounds to 60.00s
	dur2 := std_time.Duration.from_millis(59_999)
	assert format_duration(dur2) == '60.00s'
}

fn test_format_duration_minutes() {
	// Durations ≥ 1 minute should be printed mmss.
	dur := std_time.Duration.from_millis(75_000) // 1m15s
	assert format_duration(dur) == '1m 15s'

	dur_exact := std_time.Duration.from_millis(60_000) // 1m0s
	assert format_duration(dur_exact) == '1m 00s'

	dur_long := std_time.Duration.from_millis(3_601_000)
	assert format_duration(dur_long) == '60m 01s'
}

fn test_format_duration_one_hour_has_space() {
	dur_hour := std_time.Duration.from_millis(3_600_000)
	assert format_duration(dur_hour) == '60m 00s'
}
