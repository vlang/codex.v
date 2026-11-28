module serde_json

// STUB: serde::Serialize for serde_json::Value uses the existing complete Value
// serializer; callers retain their borrowed tree and serialization errors stay typed.
pub fn (value &Value) serialize_json() !string {
	return value.to_string()
}

// STUB: serde_json::to_vec invokes the same explicit Serialize implementation as
// to_string. V represents UTF-8 strings and byte vectors separately, requiring
// an owned byte-array conversion at this external serialization boundary.
pub fn to_vec[T](value &T) ![]u8 {
	encoded := to_string(value)!
	return encoded.bytes()
}

// STUB: serde_json::to_value for an existing Value clones its tree directly.
// Other translated Serialize implementations produce JSON text; parse that text
// into the same Value representation while preserving either serialization error.
pub fn to_value[T](value &T) !Value {
	$if T is Value {
		return value.clone()
	} $else {
		encoded := to_string(value)!
		return from_str(&encoded)
	}
}
