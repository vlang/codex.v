module request_user_input

import serde_json
import std_fmt
import std_iter

// Serde's visitors receive either the text deserializer or serde_json's
// consuming Value deserializer. Keep those inputs distinct: the former retains
// duplicate map entries; the latter moves each owned payload without reparsing.
type FieldValue = RawFieldValue | serde_json.Value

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
	from_text   bool
	fields      []FieldEntry
	sequence    []FieldValue
}

fn raw_input(text &string) !FieldValue {
	return FieldValue(RawFieldValue{ raw: serde_json.raw_json_value(text)! })
}

fn field_unexpected(value &FieldValue) !string {
	match value {
		RawFieldValue {
			if value.raw.text.starts_with('"') {
				string_value := value.raw.string_owned()!
				return 'string ${std_fmt.debug_string(&string_value)}'
			}
			number := serde_json.deserialize_content_number(&value.raw.text)!
			return match number.kind {
				.signed { 'integer `${number.signed_value}`' }
				.unsigned { 'integer `${number.unsigned_value}`' }
				.map { 'number' }
				.not_number { value.raw.unexpected() }
			}
		}
		serde_json.Value {
			// With arbitrary_precision, Number::unexpected is Other("number").
			if value.is_number() { return 'number' }
			if value.is_string() {
				string_value := value.as_str()
				return 'string ${std_fmt.debug_string(string_value.value)}'
			}
			if value.is_null() { return 'null' }
			if boolean := value.as_bool() { return 'boolean `${boolean}`' }
			if value.is_array() { return 'sequence' }
			return 'map'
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
				return StructInput{ from_text: true, fields: fields }
			}
			if value.raw.text.starts_with('[') {
				mut sequence := []FieldValue{}
				mut iter := std_iter.owned_array(value.raw.sequence_values()!).into_iter()
				for {
					item := iter.next() or { break }
					sequence << FieldValue(RawFieldValue{ raw: item, parent_depth: value.parent_depth + 1 })
				}
				return StructInput{ is_sequence: true, from_text: true, sequence: sequence }
			}
			return error('invalid type: ${field_unexpected(&FieldValue(value))!}, expected ${*name}')
		}
		serde_json.Value {
			if !value.is_object() && !value.is_array() {
				return error('invalid type: ${field_unexpected(&FieldValue(value))!}, expected ${*name}')
			}
			variant := value.into_variant()
			match variant {
				serde_json.Map {
					mut fields := []FieldEntry{}
					mut iter := variant.into_iter()
					for {
						entry := iter.next() or { break }
						fields << FieldEntry{ name: entry.key, value: FieldValue(entry.value) }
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
				else { panic('checked object or array variant') }
			}
		}
	}
}

fn field_string(value FieldValue) !string {
	match value {
		RawFieldValue {
			if !value.raw.text.starts_with('"') {
				return error('invalid type: ${field_unexpected(&FieldValue(value))!}, expected a string')
			}
			return value.raw.string_owned()
		}
		serde_json.Value {
			if !value.is_string() {
				return error('invalid type: ${field_unexpected(&FieldValue(value))!}, expected a string')
			}
			variant := value.into_variant()
			if variant is string { return variant }
			panic('checked string variant')
		}
	}
}

fn field_bool(value FieldValue) !bool {
	match value {
		RawFieldValue {
			if value.raw.text == 'true' { return true }
			if value.raw.text == 'false' { return false }
			return error('invalid type: ${field_unexpected(&FieldValue(value))!}, expected a boolean')
		}
		serde_json.Value {
			return value.as_bool() or {
				return error('invalid type: ${field_unexpected(&FieldValue(value))!}, expected a boolean')
			}
		}
	}
}

fn field_u64(value FieldValue) !u64 {
	match value {
		RawFieldValue { return serde_json.deserialize_u64(&value.raw.text) }
		serde_json.Value {
			if value.is_number() {
				// Number::deserialize_u64 parses its arbitrary-precision String
				// directly and returns invalid_number on a failed u64 parse.
				return value.as_u64() or { return error('invalid number') }
			}
			return error('invalid type: ${field_unexpected(&FieldValue(value))!}, expected u64')
		}
	}
}

fn field_is_null(value &FieldValue) bool {
	match value {
		RawFieldValue { return value.raw.text == 'null' }
		serde_json.Value { return value.is_null() }
	}
}

struct OptionBool {
	value ?bool
}

struct OptionU64 {
	value ?u64
}

struct OptionOptions {
	value ?[]RequestUserInputQuestionOption
}

fn field_option_bool(value FieldValue) !OptionBool {
	if field_is_null(&value) { return OptionBool{} }
	return OptionBool{ value: field_bool(value)! }
}

fn field_option_u64(value FieldValue) !OptionU64 {
	if field_is_null(&value) { return OptionU64{} }
	return OptionU64{ value: field_u64(value)! }
}

fn field_sequence(value FieldValue) ![]FieldValue {
	match value {
		RawFieldValue {
			if !value.raw.text.starts_with('[') {
				return error('invalid type: ${field_unexpected(&FieldValue(value))!}, expected a sequence')
			}
			if value.parent_depth >= 127 { return error('recursion limit exceeded') }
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
				return error('invalid type: ${field_unexpected(&FieldValue(value))!}, expected a sequence')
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
			panic('checked array variant')
		}
	}
}

fn field_map(value FieldValue) ![]FieldEntry {
	is_map := match value {
		RawFieldValue { value.raw.text.starts_with('{') }
		serde_json.Value { value.is_object() }
	}
	if !is_map { return error('invalid type: ${field_unexpected(&value)!}, expected a map') }
	name := 'a map'
	return struct_input(value, &name)!.fields
}

fn invalid_length(index int, name &string, count int) IError {
	elements := if count == 1 { 'element' } else { 'elements' }
	return error('invalid length ${index}, expected struct ${*name} with ${count} ${elements}')
}

fn finish_sequence(from_text bool, actual int, consumed int) ! {
	if actual <= consumed { return }
	if from_text { return error('trailing characters') }
	return error('invalid length ${actual}, expected fewer elements in array')
}
