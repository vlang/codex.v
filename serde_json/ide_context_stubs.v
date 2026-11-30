module serde_json

// STUB: serde_json::from_value consumes a Value and invokes the target's explicit
// Deserialize implementation. V cannot invoke a generic static method, so its
// typed callback explicitly supplies the derive without importing the target.
pub fn from_value[T](value Value, deserialize fn (&Value) !T) !T {
	return deserialize(&value)
}

// Source: src/value/mod.rs and src/value/index.rs, serde_json::Value::is_object observes the existing typed JSON owner.
pub fn (value &Value) is_object() bool {
	return value.kind == .object
}

// Source: src/value/mod.rs and src/value/index.rs, serde_json::Value::is_array observes the existing typed JSON owner.
pub fn (value &Value) is_array() bool {
	return value.kind == .array
}

// STUB: Value::as_array().len() without cloning the borrowed array.
// The success projection is translated; this Result error is not the source Option API.
pub fn (value &Value) array_len() !int {
	if value.kind != .array {
		return error('invalid type, expected a sequence')
	}
	return value.children.len
}

// Source: src/value/mod.rs and src/value/index.rs, Value::get(usize) retains the owner's element storage. The existing
// BorrowedValue wrapper avoids V's unsupported optional resource-bearing refs.
pub fn (value &Value) get_index(index int) BorrowedValue {
	if value.kind == .array && index >= 0 && index < value.children.len {
		return BorrowedValue{ has_value: true, value: &value.children[index] }
	}
	return BorrowedValue{}
}

// Source: serde_json src/value/mod.rs::as_u64 with arbitrary_precision.
// If the Value is an integer, represent it as u64 if possible. Returns None otherwise.
pub fn (value &Value) as_u64() ?u64 {
	if value.kind != .number { return none }
	return parse_rust_u64(&value.text)
}

// serde_json::from_value forwards ownership to Deserialize::deserialize.
// V's callback makes that static trait dispatch explicit without borrowing or
// serializing the consumed tree; the target's visitor moves the active payload.
pub fn from_value_owned[T](value Value, deserialize fn (Value) !T) !T {
	return deserialize(value)
}
