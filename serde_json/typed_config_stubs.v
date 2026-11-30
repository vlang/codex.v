module serde_json

// serde_json 1.0.149 at 4f6dbfac79647d032b0997b5ab73022340c6dab7:
// src/value/mod.rs (accessors and derived Clone/Eq), src/value/from.rs,
// src/value/index.rs, and src/map.rs. Selected owned/borrowed Value operations;
// this does not implement the complete generic Serde trait ecosystem.

// serde_json::Value's PartialEq compares owned contents recursively.
// V's generated equality currently compares backing storage for these recursive
// arrays; explicit shared comparison preserves independently cloned JSON values.
pub fn (left &Value) equals(right &Value) bool {
	if left.kind != right.kind {
		return false
	}
	match left.kind {
		.null_value { return true }
		.boolean, .string_value { return left.text == right.text }
		.number {
			// arbitrary_precision Number derives Eq for its original String.
			// Decimal spelling and the signs of floating zero remain distinct.
			return left.text == right.text
		}
		.array {
			if left.children.len != right.children.len {
				return false
			}
			for index in 0 .. left.children.len {
				if !(&left.children[index]).equals(&right.children[index]) {
					return false
				}
			}
			return true
		}
		.object {
			if left.keys.len != right.keys.len {
				return false
			}
			for index in 0 .. left.keys.len {
				value := right.get(&left.keys[index])
				if !value.has_value || !(&left.children[index]).equals(value.value) {
					return false
				}
			}
			return true
		}
	}
}

// V's equality operator delegates to the same derived Eq operation as Rust.
pub fn (left &Value) == (right &Value) bool {
	return left.equals(right)
}
