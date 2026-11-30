module serde_json

// STUB: serde's struct visitor input preserves repeated object fields so derived
// Deserialize can reject duplicates; the general Value parser intentionally cannot.
pub struct StructField {
pub:
	name  string
	value Value
}

// STUB: serde's map/sequence struct representations, needed by VersionInfo's derive.
pub struct StructInput {
pub:
	is_sequence bool
	fields      []StructField
	sequence    []Value
}

// STUB: serde_json's derived-struct visitor boundary. Nested values reuse the
// existing strict Value parser; top-level object fields retain their source order.
pub fn deserialize_struct(text &string, known_fields &[]string) !StructInput {
	mut parser := Parser{ text: text, slice_input: true }
	parser.skip_space()
	if parser.position < text.len && (*text)[parser.position] == `[` {
		value := parser.parse_value()!
		parser.skip_space()
		if parser.position != text.len {
			return error('trailing characters')
		}
		return StructInput{ is_sequence: true, sequence: value.children }
	}
	if parser.take()! != `{` {
		return error('expected struct object or array')
	}
	parser.depth = 1
	mut fields := []StructField{}
	parser.skip_space()
	if parser.position < text.len && (*text)[parser.position] == `}` {
		parser.position++
	} else {
		for {
			parser.skip_space()
			name := parser.parse_string()!
			parser.skip_space()
			if parser.take()! != `:` {
				return error('expected colon')
			}
			if known_fields.contains(name) {
				value := parser.parse_value()!
				fields << StructField{ name: name, value: value }
			} else {
				parser.ignore_value()!
			}
			parser.skip_space()
			separator := parser.take()!
			if separator == `}` {
				break
			}
			if separator != `,` {
				return error('expected comma')
			}
		}
	}
	parser.skip_space()
	if parser.position != text.len {
		return error('trailing characters')
	}
	return StructInput{ fields: fields }
}

// STUB: serde_json's typed serialization entry calls the translated serde derive.
// V has no Rust proc-macro derive, so the target supplies serialize_json explicitly.
pub fn to_string[T](value &T) !string {
	return value.serialize_json()
}

// STUB: borrowed Value string extraction supplies the owned String constructed by
// serde Deserialize. V cannot return a borrowed string slice; this copy is explicit.
pub fn (value &Value) string_owned() !string {
	if value.kind != .string_value {
		return error('expected a string')
	}
	return value.text.clone()
}

// src/value/mod.rs::is_null matches Value::Null independently of strings.
pub fn (value &Value) is_null() bool {
	return value.kind == .null_value
}
