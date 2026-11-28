module chrono

// STUB: chrono 0.4.43 DateTime::<Utc>::from_timestamp validates the complete
// supported Gregorian range and permits leap-second nanoseconds only at :59.
pub fn DateTimeUtc.from_timestamp(seconds i64, nanoseconds u32) ?DateTimeUtc {
	min_seconds := timestamp_days(-262143, 1, 1) * 86400
	max_seconds := timestamp_days(262142, 12, 31) * 86400 + 86399
	second_of_minute := ((seconds % 60) + 60) % 60
	if seconds < min_seconds || seconds > max_seconds || nanoseconds >= 2_000_000_000
		|| (nanoseconds >= 1_000_000_000 && second_of_minute != 59) {
		return none
	}
	return DateTimeUtc{ seconds: seconds, nanoseconds: nanoseconds }
}
