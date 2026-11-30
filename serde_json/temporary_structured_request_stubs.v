module serde_json

// serde_json 1.0.149 at 4f6dbfac79647d032b0997b5ab73022340c6dab7:
// src/value/mod.rs (accessors and derived Clone/Eq), src/value/from.rs,
// src/value/index.rs, and src/map.rs. Selected owned/borrowed Value operations;
// this does not implement the complete generic Serde trait ecosystem.

// serde_json::Value::from(bool), retaining a JSON boolean rather than text.
pub fn Value.boolean(value bool) Value {
	return Value{ kind: .boolean, text: if value { 'true' } else { 'false' } }
}

// serde_json::Value::from(String) consumes the owned string.
pub fn Value.string(value string) Value {
	return Value{ kind: .string_value, text: value }
}

// serde_json::Value::Object consumes an owned JSON object.
pub fn Value.object(values map[string]Value) Value {
	mut keys := []string{cap: values.len}
	mut children := []Value{cap: values.len}
	for key, value in values {
		keys << key
		children << value
	}
	return Value{ kind: .object, keys: keys, children: children }
}

// Value's derived Clone owns all strings and recursively owns its children.
pub fn (value &Value) clone() Value {
	mut children := []Value{cap: value.children.len}
	for index in 0 .. value.children.len {
		children << (&value.children[index]).clone()
	}
	mut keys := []string{cap: value.keys.len}
	for index in 0 .. value.keys.len {
		// Map's Clone recursively invokes String::clone for every owned key.
		// V array.clone alone copies the string descriptors in a normal build.
		keys << value.keys[index].clone()
	}
	return Value{ kind: value.kind, text: value.text.clone(), keys: keys, children: children }
}

// the observed Value::as_object().keys().cloned() boundary. None preserves
// a non-object value; returned keys are owned exactly as the Rust cloned iterator.
pub fn (value &Value) object_keys() ?[]string {
	if value.kind != .object {
		return none
	}
	mut result := []string{cap: value.keys.len}
	for index in 0 .. value.keys.len { result << value.keys[index].clone() }
	return result
}

// Value::as_bool returns an allocation-free optional scalar.
pub fn (value &Value) as_bool() ?bool {
	if value.kind != .boolean {
		return none
	}
	return value.text == 'true'
}

// borrowed Value object lookup, guarded so an absent entry never forms an
// optional resource-bearing reference (unsupported by V's C generator).
pub struct BorrowedValue {
pub:
	has_value bool
	value     &Value = unsafe { nil }
}

// Value::get retains its owner's storage and never clones the payload.
pub fn (value &Value) get(name &string) BorrowedValue {
	if value.kind == .object {
		for index in 0 .. value.keys.len {
			if value.keys[index] == *name {
				return BorrowedValue{ has_value: true, value: &value.children[index] }
			}
		}
	}
	return BorrowedValue{}
}
