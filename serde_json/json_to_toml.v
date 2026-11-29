module serde_json

import math
import std_iter

#include <stdlib.h>

fn C.strtod(text &char, end &&char) f64

// Dependency translation from serde_json 1.0.149, commit
// 4f6dbfac79647d032b0997b5ab73022340c6dab7: src/value/mod.rs,
// src/value/from.rs, src/number.rs, and src/map.rs. MIT license:
// LICENSE-SERDE-JSON-MIT.
//
// Value already uses a private tag with owned text/children/key storage. This
// sum type exposes the source enum's consuming match without cloning that
// storage or changing the existing Value representation.
pub type ValueVariant = Null | bool | Number | string | Array | Map

// Represents a JSON null value.
pub struct Null {}

// Represents a JSON number, whether integer or floating point.
//
// Codex's exec-server-protocol enables arbitrary_precision, whose Number::N
// is String. The existing from_str parser still normalizes bounded numbers;
// this dependency boundary does not replace or extend that parser.
@[noinit]
pub struct Number {
	n string
}

// The owned Vec<Value> payload of Value::Array. The wrapper prevents V's
// ownership compiler from implicitly cloning a smartcast array when it is
// passed by value; the source match must move the original allocation.
pub struct Array {
	values []Value
}

// Vec<Value>::into_iter, using the existing consuming Vec representation.
pub fn (array Array) into_iter() std_iter.ArrayIntoIter[Value] {
	return std_iter.owned_array(array.values).into_iter()
}

// Represents a JSON key/value type. These parallel owned arrays are the
// existing Value object's insertion-ordered Map representation. Codex's TUI
// enables serde_json's preserve_order feature.
pub struct Map {
	keys   []string
	values []Value
}

// V representation of moving the payload out of serde_json::Value's enum.
pub fn (value Value) into_variant() ValueVariant {
	return match value.kind {
		.null_value { Null{} }
		.boolean { value.text == 'true' }
		.number { Number{ n: value.text } }
		.string_value { value.text }
		.array { Array{ values: value.children } }
		.object { Map{ keys: value.keys, values: value.children } }
	}
}

// If the Number is an integer, represent it as i64 if possible. Returns
// None otherwise. The arbitrary_precision source branch parses its string.
pub fn (number &Number) as_i64() ?i64 {
	return backend_banners_parse_decimal_i64(&number.n, true)
}

// Represents the number as f64 if possible. Returns None otherwise.
pub fn (number &Number) as_f64() ?f64 {
	// Rust's str::parse<f64> is mapped to the C runtime's correctly rounded
	// decimal conversion for Number's JSON-number grammar. V's atof64 keeps
	// only 18 significant digits, so it cannot represent this source operation
	// for arbitrary_precision values. Require the complete string, then apply
	// the source's is_finite filter; underflow to signed zero remains Some.
	// This mapping uses the V program's unchanged C numeric locale and
	// round-to-nearest-even environment; the repository does not mutate either.
	mut end := &char(unsafe { nil })
	value := unsafe { C.strtod(number.n.str, &end) }
	if end == &char(number.n.str) || end != unsafe { &char(number.n.str + number.n.len) }
		|| math.is_inf(value, 0) || math.is_nan(value) {
		return none
	}
	return value
}

// Converts a finite f64 to a Number. Infinite or NaN values are not JSON
// numbers. The existing JSON float formatter supplies the source's owned
// formatted-string boundary.
pub fn Number.from_f64(value f64) ?Number {
	if math.is_inf(value, 0) || math.is_nan(value) {
		return none
	}
	return Number{ n: format_float(value) }
}

// Expansion of src/number.rs's impl_from_signed! for i64.
pub fn Number.from_i64(value i64) Number {
	return Number{ n: value.str() }
}

// Expansion of src/number.rs's impl_from_unsigned! for u64.
pub fn Number.from_u64(value u64) Number {
	return Number{ n: value.str() }
}

// Not public API. Only tests use this.
// This is the source's hidden arbitrary_precision constructor, not a parser.
// Callers must uphold Number's JSON-number grammar; input is not validated.
pub fn Number.from_string_unchecked(n string) Number {
	return Number{ n: n }
}

// Number's Display delegates to its string with arbitrary_precision enabled;
// ToString creates an owned result from that borrowed display.
pub fn (number &Number) to_string() string {
	return number.n.clone()
}

// Convert Number to Value::Number.
pub fn Value.from_number(number Number) Value {
	return Value{ kind: .number, text: number.n }
}

// The (String, Value) item returned by serde_json::map::IntoIter.
pub struct MapEntry {
pub:
	key   string
	value Value
}

// An owning iterator over a serde_json::Map's entries.
pub struct MapIntoIter {
mut:
	keys   []string
	values []Value
}

// serde_json::Map's IntoIterator implementation, consuming its storage.
pub fn (object Map) into_iter() MapIntoIter {
	mut iter := MapIntoIter{ keys: object.keys, values: object.values }
	// As in the existing std_iter Vec adapter, reverse in place and pop so V
	// moves owning elements rather than cloning them during value iteration.
	// The parallel arrays have equal length by Value's object invariant.
	iter.keys.reverse_in_place()
	iter.values.reverse_in_place()
	return iter
}

// Iterator::next from src/map.rs's delegate_iterator! expansion, specialized
// to the existing parallel-array representation of the underlying IndexMap.
pub fn (mut iter MapIntoIter) next() ?MapEntry {
	if iter.keys.len == 0 {
		return none
	}
	return MapEntry{ key: iter.keys.pop(), value: iter.values.pop() }
}
