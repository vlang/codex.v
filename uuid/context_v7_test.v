module uuid

import math.unsigned

// Source: uuid 1.20.0 timestamp.rs::context::v7_support::tests.
fn test_context() {
	subsec_nanos := u32(812_946_000)
	mut context := ContextV7.new()
	ts1 := Timestamp.from_unix(mut context, 1_496_854_535, subsec_nanos)
	assert 42 == ts1.usable_counter_bits
	// Backwards second.
	ts2 := Timestamp.from_unix(mut context, 1_496_854_534, subsec_nanos)
	// The backwards time should be ignored; the counter should still increment.
	assert ts1.seconds == ts2.seconds
	assert ts1.subsec_nanos == ts2.subsec_nanos
	assert ts1.counter_value + unsigned.uint128_from_64(1) == ts2.counter_value
	// Forwards second.
	ts3 := Timestamp.from_unix(mut context, 1_496_854_536, subsec_nanos)
	// The counter should have reseeded.
	assert ts2.counter_value + unsigned.uint128_from_64(1) != ts3.counter_value
	assert unsigned.uint128_zero != ts3.counter_value
}

fn test_context_wrap() {
	seconds := u64(1_496_854_535)
	subsec_nanos := u32(812_946_000)
	// This context will wrap.
	mut context := ContextV7{
		timestamp: ReseedingTimestamp.from_ts(seconds, subsec_nanos)
		adjust:    Adjust.by_millis(0)
		precision: Precision{ bits: 0, mask: 0, factor: 0, shift: 0 }
		counter:   Counter{ value: ~u64(0) >> 22 }
	}
	timestamp := Timestamp.from_unix(mut context, seconds, subsec_nanos)
	// The timestamp should be incremented by 1ms.
	assert seconds == timestamp.seconds
	assert subsec_nanos + 1_000_000 == timestamp.subsec_nanos
	// The counter should have reseeded.
	assert timestamp.counter_value < unsigned.uint128_from_64(~u64(0) >> 22)
	assert unsigned.uint128_zero != timestamp.counter_value
}

fn test_context_shift() {
	seconds := u64(1_496_854_535)
	subsec_nanos := u32(812_946_000)
	mut context := ContextV7.new().with_adjust_by_millis(1)
	timestamp := Timestamp.from_unix(mut context, seconds, subsec_nanos)
	actual_seconds, actual_nanos := timestamp.to_unix()
	assert actual_seconds == 1_496_854_535
	assert actual_nanos == 813_946_000
}

fn test_context_additional_precision() {
	seconds := u64(1_496_854_535)
	subsec_nanos := u32(812_946_000)
	mut context := ContextV7.new().with_additional_precision()
	ts1 := Timestamp.from_unix(mut context, seconds, subsec_nanos)
	// NOTE: Future changes in rounding may change this value slightly.
	assert unsigned.uint128_from_64(3861) == ts1.counter_value.rsh(30)
	assert ts1.counter_value < unsigned.uint128_from_64(~u64(0) >> 22)
	// Generate another timestamp; it should continue to sort.
	ts2 := Timestamp.from_unix(mut context, seconds, subsec_nanos)
	assert Uuid.new_v7(ts1) < Uuid.new_v7(ts2)
	// Generate another timestamp with an extra nanosecond.
	ts3 := Timestamp.from_unix(mut context, seconds, subsec_nanos + 1)
	assert Uuid.new_v7(ts2) < Uuid.new_v7(ts3)
}

fn test_context_overflow() {
	seconds := ~u64(0)
	subsec_nanos := ~u32(0)
	// Ensure we do not panic.
	contexts := [ContextV7.new(), ContextV7.new().with_additional_precision(),
		ContextV7.new().with_adjust_by_millis(~u32(0))]
	for value in contexts {
		mut context := value
		Timestamp.from_unix(mut context, seconds, subsec_nanos)
	}
}
