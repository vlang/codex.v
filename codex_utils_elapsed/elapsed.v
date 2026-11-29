module codex_utils_elapsed

import std_time

// Translated from codex-rs/utils/elapsed/src/lib.rs at
// 8e694e955ae02ca737230a5468c55d5847074072.

// Convert a std_time.Duration into a human-readable, compact string.
//
// Formatting rules:
// * < 1 s  ->  "{milli}ms"
// * < 60 s ->  "{sec:.2}s" (two decimal places)
// * >= 60 s ->  "{min}m {sec:02}s"
pub fn format_duration(duration std_time.Duration) string {
	// Rust's u128 `as i64` discards the high 64 bits, then interprets the
	// retained bits as signed. Keep that cast without narrowing Duration.
	millis := i64(duration.as_millis().lo)
	return format_elapsed_millis(millis)
}

fn format_elapsed_millis(millis i64) string {
	if millis < 1_000 {
		return '${millis}ms'
	} else if millis < 60_000 {
		// V's fixed interpolation rounds half up; the translated Rust formatter
		// retains the source's ties-to-even rule for exactly halfway values.
		return float_fixed_string(f64(millis) / 1_000.0, .minus, 2) + 's'
	} else {
		minutes := millis / 60_000
		seconds := (millis % 60_000) / 1_000
		return '${minutes}m ${seconds:02}s'
	}
}
