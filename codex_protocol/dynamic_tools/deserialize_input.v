module dynamic_tools

import encoding.utf8
import serde_json
import std_iter

// The same serde_derive visitor can receive serde_json's text deserializer or
// its consuming Value deserializer. This private sum keeps those two inputs
// distinct: text retains duplicate fields, while owned Value payloads move
// through the visitor without a JSON round trip or an implicit deep clone.
type FieldValue = RawFieldValue | serde_json.Value

// A text deserializer carries its enclosing container budget into every
// nested visitor. An owned Value deserializer has no text recursion budget.
struct RawFieldValue {
	raw          serde_json.RawJsonValue
	parent_depth int
}

struct FieldEntry {
	name  string
	value FieldValue
}

struct StructInput {
	is_sequence bool
	fields      []FieldEntry
	sequence    []FieldValue
}

struct TaggedInput {
	tag   string
	input StructInput
}

fn raw_input(text &string) !FieldValue {
	if !utf8.validate(text.str, text.len) { return error('invalid unicode code point') }
	return FieldValue(RawFieldValue{ raw: serde_json.raw_json_value(text)! })
}

fn field_unexpected(value &FieldValue) string {
	match value {
		RawFieldValue { return value.raw.unexpected() }
		serde_json.Value {
			// Error formatting observes the borrowed value. Actual deserialization
			// below consumes its typed payload and never goes through this string.
			raw := serde_json.RawJsonValue{ text: value.to_string() }
			return raw.unexpected()
		}
	}
}

fn struct_input(value FieldValue, name &string) !StructInput {
	match value {
		RawFieldValue {
			if value.parent_depth >= 127 && (value.raw.text.starts_with('{') || value.raw.text.starts_with('[')) {
				return error('recursion limit exceeded')
			}
			if value.raw.text.starts_with('{') {
				mut fields := []FieldEntry{}
				mut iter := std_iter.owned_array(value.raw.object_fields()!).into_iter()
				for {
					field := iter.next() or { break }
					fields << FieldEntry{ name: field.name, value: FieldValue(RawFieldValue{ raw: field.value, parent_depth: value.parent_depth + 1 }) }
				}
				return StructInput{ fields: fields }
			}
			if value.raw.text.starts_with('[') {
				mut sequence := []FieldValue{}
				mut iter := std_iter.owned_array(value.raw.sequence_values()!).into_iter()
				for {
					item := iter.next() or { break }
					sequence << FieldValue(RawFieldValue{ raw: item, parent_depth: value.parent_depth + 1 })
				}
				return StructInput{ is_sequence: true, sequence: sequence }
			}
			return error('invalid type: ${value.raw.unexpected()}, expected ${*name}')
		}
		serde_json.Value {
			if !value.is_object() && !value.is_array() {
				return error('invalid type: ${field_unexpected(&FieldValue(value))}, expected ${*name}')
			}
			variant := value.into_variant()
			match variant {
				serde_json.Map {
					mut fields := []FieldEntry{}
					mut iter := variant.into_iter()
					for {
						field := iter.next() or { break }
						fields << FieldEntry{ name: field.key, value: FieldValue(field.value) }
					}
					return StructInput{ fields: fields }
				}
				serde_json.Array {
					mut sequence := []FieldValue{}
					mut iter := variant.into_iter()
					for {
						item := iter.next() or { break }
						sequence << FieldValue(item)
					}
					return StructInput{ is_sequence: true, sequence: sequence }
				}
				else { panic('checked Value map/sequence variant') }
			}
		}
	}
}

// serde's TaggedContentVisitor removes the tag and buffers the remaining
// content. Retaining the raw nested input additionally preserves duplicate
// fields for the next derived visitor, unlike buffering into a JSON Value.
fn tagged_input(value FieldValue, name &string) !TaggedInput {
	input := struct_input(value, name)!
	if input.is_sequence {
		mut iter := std_iter.owned_array(input.sequence).into_iter()
		tag_value := iter.next() or { return error('invalid length 0, expected ${*name}') }
		tag := field_string(tag_value)!
		mut sequence := []FieldValue{}
		for {
			field := iter.next() or { break }
			validate_buffered_content(&field)!
			sequence << field
		}
		return TaggedInput{ tag: tag, input: StructInput{ is_sequence: true, sequence: sequence } }
	}
	mut fields := []FieldEntry{}
	mut tag := ''
	mut seen := false
	mut iter := std_iter.owned_array(input.fields).into_iter()
	for {
		field := iter.next() or { break }
		if field.name == 'type' {
			if seen { return error('duplicate field `type`') }
			tag = field_string(field.value)!
			seen = true
		} else {
			validate_buffered_content(&field.value)!
			fields << field
		}
	}
	if !seen { return error('missing field `type`') }
	return TaggedInput{ tag: tag, input: StructInput{ fields: fields } }
}

fn validate_buffered_content(value &FieldValue) ! {
	if value is RawFieldValue {
		// Internally tagged serde enums buffer Content, so even fields ignored
		// by the variant pass through Value's number/depth validation. Keep the
		// raw form for duplicate-preserving nested struct visits afterward.
		_ := serde_json.deserialize_content_at_depth(&value.raw.text, value.parent_depth)!
	}
}

fn field_string(value FieldValue) !string {
	match value {
		RawFieldValue { return value.raw.string_owned()! }
		serde_json.Value {
			if !value.is_string() {
				return error('invalid type: ${field_unexpected(&FieldValue(value))}, expected a string')
			}
			variant := value.into_variant()
			if variant is string { return variant }
			panic('checked Value string variant')
		}
	}
}

fn field_json(value FieldValue) !serde_json.Value {
	match value {
		RawFieldValue {
			return serde_json.deserialize_value_at_depth(&value.raw.text, value.parent_depth)!
		}
		serde_json.Value { return value }
	}
}

fn field_bool(value FieldValue) !bool {
	match value {
		RawFieldValue {
			if value.raw.text == 'true' { return true }
			if value.raw.text == 'false' { return false }
			return error('invalid type: ${value.raw.unexpected()}, expected a boolean')
		}
		serde_json.Value {
			return value.as_bool() or {
				return error('invalid type: ${field_unexpected(&FieldValue(value))}, expected a boolean')
			}
		}
	}
}

fn field_i64(value FieldValue) !i64 {
	json := field_json(value)!
	return json.as_i64() or {
		return error('invalid type: ${field_unexpected(&FieldValue(json))}, expected i64')
	}
}

fn field_is_null(value &FieldValue) bool {
	match value {
		RawFieldValue { return value.raw.text == 'null' }
		serde_json.Value { return value.is_null() }
	}
}

fn field_option_string(value FieldValue) !OptionString {
	if field_is_null(&value) { return OptionString{} }
	return OptionString{ value: field_string(value)! }
}

fn field_option_bool(value FieldValue) !OptionBool {
	if field_is_null(&value) { return OptionBool{} }
	return OptionBool{ value: field_bool(value)! }
}

// Named wrappers retain serde's Result<Option<T>> without erasing an error.
struct OptionString {
	value ?string
}

struct OptionBool {
	value ?bool
}

fn field_sequence(value FieldValue) ![]FieldValue {
	match value {
		RawFieldValue {
			if value.parent_depth >= 127 && (value.raw.text.starts_with('{') || value.raw.text.starts_with('[')) {
				return error('recursion limit exceeded')
			}
			mut sequence := []FieldValue{}
			mut iter := std_iter.owned_array(value.raw.sequence_values()!).into_iter()
			for {
				item := iter.next() or { break }
				sequence << FieldValue(RawFieldValue{ raw: item, parent_depth: value.parent_depth + 1 })
			}
			return sequence
		}
		serde_json.Value {
			if !value.is_array() {
				return error('invalid type: ${field_unexpected(&FieldValue(value))}, expected a sequence')
			}
			variant := value.into_variant()
			if variant is serde_json.Array {
				mut sequence := []FieldValue{}
				mut iter := variant.into_iter()
				for {
					item := iter.next() or { break }
					sequence << FieldValue(item)
				}
				return sequence
			}
			panic('checked Value array variant')
		}
	}
}

fn invalid_length(index int, name &string, count int) IError {
	return error('invalid length ${index}, expected struct ${*name} with ${count} elements')
}
