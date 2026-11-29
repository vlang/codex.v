module uuid

import math.unsigned

// Source: uuid 1.20.0 timestamp.rs::context::v7_support.
const usable_bits_v7 = 42
// Leave the most significant bit unset. The counter has at least
// 2,199,023,255,552 values before overflow, unlikely even in the worst case.
const reseed_mask = ~u64(0) >> 23
const max_counter = ~u64(0) >> 22

// An unsynchronized, reseeding counter that produces 42-bit values.
//
// This type works by:
//
// 1. Reseeding the counter each millisecond with a random 41-bit value. The 42nd bit
//    is left unset so the counter can safely increment over the millisecond.
// 2. Wrapping the counter back to zero if it overflows its 42-bit storage and adding a
//    millisecond to the timestamp.
//
// The counter can use additional sub-millisecond precision from the timestamp to better
// synchronize UUID sorting in distributed systems. In these cases, the additional precision
// is masked into the left-most 12 bits of the counter. The counter is still reseeded on
// each new millisecond, and incremented within the millisecond. This behavior may change
// in the future. The only guarantee is monotonicity.
//
// This type can be used when constructing version 7 UUIDs. When used to construct a
// version 7 UUID, the 42-bit counter will be padded with random data. This type can
// be used to maintain ordering of UUIDs within the same millisecond.
//
// This type should not be used when constructing version 1 or version 6 UUIDs.
// When used to construct a version 1 or version 6 UUID, only the 14 least significant
// bits of the counter will be used.
pub struct ContextV7 {
mut:
	timestamp ReseedingTimestamp
	counter   Counter
	adjust    Adjust
	precision Precision
}

// Construct a new context that will reseed its counter on the first
// non-zero timestamp it receives.
pub fn ContextV7.new() ContextV7 {
	return ContextV7{}
}

// Specify an amount to shift timestamps by to obfuscate their actual generation time.
pub fn (context ContextV7) with_adjust_by_millis(millis u32) ContextV7 {
	mut value := context
	value.adjust = Adjust.by_millis(millis)
	return value
}

// Use the leftmost 12 bits of the counter for additional timestamp precision.
//
// This method can provide better sorting for distributed applications that generate frequent UUIDs
// by trading a small amount of entropy for better counter synchronization. Note that the counter
// will still be reseeded on millisecond boundaries, even though some of its storage will be
// dedicated to the timestamp.
pub fn (context ContextV7) with_additional_precision() ContextV7 {
	mut value := context
	value.precision = Precision.new(12)
	return value
}

pub fn (mut context ContextV7) generate_sequence(seconds u64, nanos u32) unsigned.Uint128 {
	counter, _, _ := context.generate_timestamp_sequence(seconds, nanos)
	return counter
}

pub fn (mut context ContextV7) generate_timestamp_sequence(seconds u64, subsec_nanos u32) (unsigned.Uint128, u64, u32) {
	adjusted_seconds, adjusted_nanos := context.adjust.apply(seconds, subsec_nanos)
	advanced, should_reseed := context.timestamp.advance(adjusted_seconds, adjusted_nanos)
	mut timestamp := advanced
	mut counter := Counter{}
	if should_reseed {
		// If observed system time shifted forwards, regenerate the counter.
		counter = Counter.reseed(&context.precision, &timestamp)
	} else {
		// If observed system time has not shifted forwards, increment the counter.
		// If incoming time is earlier than the last observed one, use the latter.
		// This may happen when the system clock jitters or counter overflow has
		// artificially incremented the timestamp.
		counter = context.counter.increment(&context.precision, &timestamp)
		// Unlikely: wrap an overflowed 42-bit counter and increment the timestamp.
		// Until observed time passes that value, retain it for monotonicity.
		if counter.has_overflowed() {
			// Increment the timestamp by 1ms and reseed the counter.
			timestamp = timestamp.increment()
			counter = Counter.reseed(&context.precision, &timestamp)
		}
	}
	context.timestamp = timestamp
	context.counter = counter
	return unsigned.uint128_from_64(counter.value), timestamp.seconds, timestamp.subsec_nanos
}

pub fn (context ContextV7) usable_bits() int { return usable_bits_v7 }

struct Adjust {
	by_ns unsigned.Uint128
}

fn Adjust.by_millis(millis u32) Adjust {
	return Adjust{ by_ns: saturating_mul_u128_u64(unsigned.uint128_from_64(millis), 1_000_000) }
}

fn (adjust &Adjust) apply(seconds u64, nanos u32) (u64, u32) {
	if adjust.by_ns.is_zero() {
		// No shift applied.
		return seconds, nanos
	}
	ts := saturating_add_u128(saturating_add_u128(saturating_mul_u128_u64(unsigned.uint128_from_64(seconds), 1_000_000_000), unsigned.uint128_from_64(nanos)), adjust.by_ns)
	quotient, remainder := ts.quo_rem_64(1_000_000_000)
	return quotient.lo, u32(remainder)
}

struct ReseedingTimestamp {
	last_seed u64
	seconds   u64
mut:
	subsec_nanos u32
}

fn (timestamp ReseedingTimestamp) advance(seconds u64, nanos u32) (ReseedingTimestamp, bool) {
	incoming := ReseedingTimestamp.from_ts(seconds, nanos)
	if incoming.last_seed > timestamp.last_seed {
		// The incoming value is part of a new millisecond.
		return incoming, true
	} else {
		// Same or earlier millisecond. Subsecond time may have advanced, so
		// retain the larger value.
		mut value := timestamp
		value.subsec_nanos = if timestamp.subsec_nanos > nanos {
			timestamp.subsec_nanos
		} else {
			nanos
		}
		return value, false
	}
}

fn ReseedingTimestamp.from_ts(seconds u64, nanos u32) ReseedingTimestamp {
	// Reseed when the millisecond advances.
	last_seed := saturating_add_u64(saturating_mul_u64(seconds, 1_000), u64(nanos / 1_000_000))
	return ReseedingTimestamp{ last_seed: last_seed, seconds: seconds, subsec_nanos: nanos }
}

fn (timestamp ReseedingTimestamp) increment() ReseedingTimestamp {
	seconds, nanos := Adjust.by_millis(1).apply(timestamp.seconds, timestamp.subsec_nanos)
	return ReseedingTimestamp.from_ts(seconds, nanos)
}

fn (timestamp ReseedingTimestamp) submilli_nanos() u32 {
	return timestamp.subsec_nanos % 1_000_000
}

struct Precision {
	bits   int
	factor u64
	mask   u64
	shift  u64
}

fn Precision.new(bits int) Precision {
	// Paste sub-millisecond precision into the counter's most significant bits.
	mask := ~u64(0) >> u32(64 - usable_bits_v7 + bits)
	shift := u64(usable_bits_v7 - bits)
	// Reduce sub-millisecond precision to fit in the specified number of bits.
	factor := u64(999_999) / (u64(1) << u32(bits)) + 1
	return Precision{ bits: bits, factor: factor, mask: mask, shift: shift }
}

fn (precision &Precision) apply(value u64, timestamp &ReseedingTimestamp) u64 {
	if precision.bits == 0 {
		// No additional precision is being used.
		return value
	}
	additional := u64(timestamp.submilli_nanos()) / precision.factor
	return (value & precision.mask) | (additional << precision.shift)
}

struct Counter {
mut:
	value u64
}

fn Counter.reseed(precision &Precision, timestamp &ReseedingTimestamp) Counter {
	return Counter{ value: precision.apply(rng_u64() & reseed_mask, timestamp) }
}

fn (counter Counter) increment(precision &Precision, timestamp &ReseedingTimestamp) Counter {
	mut value := Counter{ value: precision.apply(counter.value, timestamp) }
	// Always increment, even when precision already set higher bits. Those bits
	// are a coarse approximation, so avoid the extra if branch either way.
	// Guaranteed never to overflow u64.
	value.value++
	return value
}

fn (counter Counter) has_overflowed() bool { return counter.value > max_counter }

// Rust wraps this process-wide context in Mutex and recovers a poisoned inner
// context before continuing. V panics terminate, so there is no unwind poison
// state to recover; the native lock still covers the entire sequence transition.
struct SharedContextV7 {}

fn shared_context_v7() SharedContextV7 { return SharedContextV7{} }

fn (mut context SharedContextV7) generate_sequence(seconds u64, nanos u32) unsigned.Uint128 {
	counter, _, _ := context.generate_timestamp_sequence(seconds, nanos)
	return counter
}

fn (context SharedContextV7) usable_bits() int { return usable_bits_v7 }
