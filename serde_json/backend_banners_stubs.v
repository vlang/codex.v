module serde_json

import std_fmt

// Source: serde_json src/value/mod.rs::as_i64 with arbitrary_precision.
// If the Value is an integer, represent it as i64 if possible. Returns None otherwise.
pub fn (value &Value) as_i64() ?i64 {
	if value.kind != .number { return none }
	return parse_rust_i64(&value.text)
}

// Existing typed-number and float-formatting callers keep the same borrowed
// entry point; the dependency operation is Rust's checked radix-10 parser.
fn backend_banners_parse_i64(text &string) ?i64 {
	if text.starts_with('+') { return none }
	return parse_rust_i64(text)
}

fn backend_banners_parse_decimal_i64(text &string, allow_plus bool) ?i64 {
	if !allow_plus && text.starts_with('+') { return none }
	return parse_rust_i64(text)
}

// src/value/index.rs::Index for str::index_or_insert. Null becomes an empty
// object; an absent key is inserted with Null. Other Value variants panic.
// The mutable borrow must end before an operation reallocates this object.
pub fn (mut value Value) index_mut(name &string) &Value {
	if value.kind == .null_value { value.kind = .object }
	if value.kind != .object {
		kind := match value.kind {
			.null_value { 'null' }
			.boolean { 'boolean' }
			.number { 'number' }
			.string_value { 'string' }
			.array { 'array' }
			.object { 'object' }
		}
		panic('cannot access key ${std_fmt.debug_string(name)} in JSON ${kind}')
	}
	// Map::entry owns this key even when its occupied branch is selected.
	key := name.clone()
	mut selected := -1
	for index in 0 .. value.keys.len {
		if value.keys[index] == key {
			selected = index
			break
		}
	}
	if selected < 0 {
		value.keys << key
		value.children << Value{}
		selected = value.children.len - 1
	}
	// The exclusive source borrow is valid until the owner is destroyed or
	// the next mutation reallocates its arrays. No reallocation follows this.
	return unsafe { &value.children[selected] }
}

// src/value/mod.rs::Value::as_array_mut's optional borrowed vector is represented with an
// explicit presence tag because V cannot safely return an optional owned ref.
pub struct MutableArray {
pub:
	has_value bool
mut:
	value &Value = unsafe { nil }
}

// src/value/mod.rs::Value::as_array_mut retains the original array without cloning it.
pub fn (mut value Value) as_array_mut() MutableArray {
	if value.kind == .array { return MutableArray{ has_value: true, value: &value } }
	return MutableArray{}
}

// alloc::vec::Vec<Value>::push consumes the new element while mutating its owner.
pub fn (mut array MutableArray) push(value Value) {
	assert array.has_value
	array.value.children << value
}

// src/value/mod.rs::Value::as_object_mut's optional map view uses a presence tag for V's
// resource-bearing optional-reference limitation.
pub struct MutableObject {
pub:
	has_value bool
mut:
	value &Value = unsafe { nil }
}

// src/value/mod.rs::Value::as_object_mut retains the original object without cloning it.
pub fn (mut value Value) as_object_mut() MutableObject {
	if value.kind == .object { return MutableObject{ has_value: true, value: &value } }
	return MutableObject{}
}

// src/map.rs::Extend for serde_json::Map consumes the incoming entries, replacing an
// existing key in place and appending new keys in the incoming iteration order.
pub fn (mut object MutableObject) extend(values map[string]Value) {
	assert object.has_value
	for key, value in values {
		object.value.insert_backend_banner_entry(key, value)
	}
}

// src/map.rs::insert delegates to IndexMap insertion with preserve_order.
// The translated parallel-array backing replaces in place or appends. An
// early return keeps each owned input in exactly one mutation branch.
fn (mut object Value) insert_backend_banner_entry(key string, value Value) {
	for index in 0 .. object.keys.len {
		if object.keys[index] == key {
			object.children[index] = value
			return
		}
	}
	object.keys << key
	object.children << value
}

// src/map.rs::serde_json::Map's Clone returns owned keys and recursively owned JSON
// children at the source test's explicit as_object().unwrap().clone boundary.
pub fn (object &BorrowedObject) clone() map[string]Value {
	assert object.has_value
	mut result := map[string]Value{}
	for index in 0 .. object.len() {
		key := object.key(index)
		value := object.get(key)
		result[key.clone()] = value.value.clone()
	}
	return result
}
