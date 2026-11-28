module chrono

fn test_from_timestamp_preserves_chrono_calendar_bounds() {
	assert DateTimeUtc.from_timestamp(-8_334_601_228_800, 0)? == DateTimeUtc{ seconds: -8_334_601_228_800 }
	assert DateTimeUtc.from_timestamp(8_210_266_876_799, 999_999_999)? == DateTimeUtc{ seconds: 8_210_266_876_799, nanoseconds: 999_999_999 }
	assert DateTimeUtc.from_timestamp(-8_334_601_228_801, 0) == none
	assert DateTimeUtc.from_timestamp(8_210_266_876_800, 0) == none
	assert DateTimeUtc.from_timestamp(i64(-9223372036854775807) - 1, 0) == none
	assert DateTimeUtc.from_timestamp(i64(9223372036854775807), 0) == none
}

fn test_from_timestamp_validates_positive_and_negative_leap_seconds() {
	assert DateTimeUtc.from_timestamp(59, 1_999_999_999)? == DateTimeUtc{ seconds: 59, nanoseconds: 1_999_999_999 }
	assert DateTimeUtc.from_timestamp(-1, 1_000_000_000)? == DateTimeUtc{ seconds: -1, nanoseconds: 1_000_000_000 }
	assert DateTimeUtc.from_timestamp(58, 1_000_000_000) == none
	assert DateTimeUtc.from_timestamp(-2, 1_000_000_000) == none
	assert DateTimeUtc.from_timestamp(59, 2_000_000_000) == none
}
