module serde_json

// Source: serde_json 1.0.149, commit 4f6dbfac79647d032b0997b5ab73022340c6dab7,
// src/value/ser.rs::Serialize for Value and src/ser.rs. See LICENSE-SERDE-JSON-MIT.
// This is the specialization for Value, an owned Vec<u8> writer, and the
// compact/default pretty formatters. Generic Serialize, user-provided I/O,
// custom formatters, and schema generation are separate dependency surfaces.
// The fixed writer cannot report an I/O error, and Value objects have String keys.

// A structure for serializing values into JSON. The Vec writer and formatter
// storage are combined here; current_indent and has_value are PrettyFormatter's
// original state. CompactFormatter has no state or extra whitespace.
struct ValueWriter {
	pretty bool
mut:
	output         []u8
	current_indent int
	has_value      bool
}

// Not public API. The source's State records whether the compound was closed
// immediately for a known zero length, has its first entry, or has later entries.
enum ValueWriteState {
	empty
	first
	rest
}

// Serialize the value as a pretty-printed String of JSON. The source's new
// PrettyFormatter defaults to two spaces for indentation.
//
// The general source API can fail for a custom Serialize implementation or
// non-string map key. Neither occurs in this Value-only specialization.
pub fn to_string_pretty(value &Value) !string {
	bytes := value_to_vec(value, true)
	// We do not emit invalid UTF-8. V's bytestr creates the owned String from
	// these bytes; unlike String::from_utf8_unchecked, it copies the buffer.
	return bytes.bytestr()
}

// Display a JSON value as a string, using the compact {} Display branch.
// Pretty output is available through to_string_pretty, the {:#} source branch.
pub fn (value &Value) to_string() string {
	bytes := value_to_vec(value, false)
	// We do not emit invalid UTF-8. This is the same owned string boundary as
	// to_string_pretty; the borrowed Value and all its payloads remain reusable.
	return bytes.bytestr()
}

// Serialize the value as a JSON byte vector. This combines to_vec/to_vec_pretty
// and to_writer/to_writer_pretty for their fixed Vec<u8> and Value types.
fn value_to_vec(value &Value, pretty bool) []u8 {
	mut serializer := ValueWriter{
		pretty: pretty
		output: []u8{cap: 128}
	}
	serializer.serialize_value(value)
	return serializer.output
}

// src/value/ser.rs::Serialize for Value dispatches each payload to Serializer.
fn (mut writer ValueWriter) serialize_value(value &Value) {
	match value.kind {
		.null_value {
			// Serializer::serialize_unit -> Formatter::write_null.
			token := 'null'
			writer.write_fragment(&token)
		}
		.boolean {
			// Serializer::serialize_bool -> Formatter::write_bool.
			token := if value.text == 'true' { 'true' } else { 'false' }
			writer.write_fragment(&token)
		}
		.number {
			// With arbitrary_precision, Number::serialize selects Compound::Number
			// and NumberStrEmitter::serialize_str -> Formatter::write_number_str.
			// The stored number is already rendered and is emitted unchanged.
			writer.write_fragment(&value.text)
		}
		.string_value {
			// Serializer::serialize_str -> format_escaped_str.
			write_escaped_string(mut writer.output, &value.text)
		}
		.array {
			// Vec<Value>::serialize -> collect_seq. Its exact size hint feeds
			// serialize_seq; every element follows Compound::SerializeSeq.
			mut state := writer.serialize_seq(value.children.len)
			for index in 0 .. value.children.len {
				writer.begin_array_value(state == .first)
				state = .rest
				writer.serialize_value(&value.children[index])
				writer.end_array_value()
			}
			if state != .empty {
				writer.end_array()
			}
		}
		.object {
			// Value::Object serializes map entries in the Map's iteration order.
			// SerializeMap::serialize_entry delegates to key and value in order.
			mut state := writer.serialize_map(value.children.len)
			for index in 0 .. value.children.len {
				writer.begin_object_key(state == .first)
				state = .rest
				// MapKeySerializer::serialize_str delegates to serialize_str.
				write_escaped_string(mut writer.output, &value.keys[index])
				writer.end_object_key()
				writer.begin_object_value()
				writer.serialize_value(&value.children[index])
				writer.end_object_value()
			}
			if state != .empty {
				writer.end_object()
			}
		}
	}
}

// Serializer::serialize_seq closes a known empty sequence immediately.
fn (mut writer ValueWriter) serialize_seq(length int) ValueWriteState {
	writer.begin_array()
	if length == 0 {
		writer.end_array()
		return .empty
	}
	return .first
}

// Serializer::serialize_map closes a known empty map immediately.
fn (mut writer ValueWriter) serialize_map(length int) ValueWriteState {
	writer.begin_object()
	if length == 0 {
		writer.end_object()
		return .empty
	}
	return .first
}

// Writes a borrowed fragment to the specified Vec writer. Formatter uses
// write_all for null, booleans, and already rendered number strings.
fn (mut writer ValueWriter) write_fragment(fragment &string) {
	for index in 0 .. fragment.len {
		writer.output << (*fragment)[index]
	}
}

// Called before every array. Writes a [ to the specified writer.
fn (mut writer ValueWriter) begin_array() {
	if writer.pretty {
		writer.current_indent++
		writer.has_value = false
	}
	writer.output << u8(`[`)
}

// Called after every array. Writes a ] to the specified writer.
fn (mut writer ValueWriter) end_array() {
	if writer.pretty {
		writer.current_indent--
		if writer.has_value {
			writer.output << u8(`\n`)
			writer.write_indent()
		}
	}
	writer.output << u8(`]`)
}

// Called before every array value. Writes a comma if needed. The pretty
// formatter also writes a newline and the current indentation.
fn (mut writer ValueWriter) begin_array_value(first bool) {
	if !first {
		writer.output << u8(`,`)
	}
	if writer.pretty {
		writer.output << u8(`\n`)
		writer.write_indent()
	}
}

// Called after every array value. PrettyFormatter records a value only after
// its complete serialization, including nested containers, has finished.
fn (mut writer ValueWriter) end_array_value() {
	if writer.pretty {
		writer.has_value = true
	}
}

// Called before every object. Writes a { to the specified writer.
fn (mut writer ValueWriter) begin_object() {
	if writer.pretty {
		writer.current_indent++
		writer.has_value = false
	}
	writer.output << u8(`{`)
}

// Called after every object. Writes a } to the specified writer.
fn (mut writer ValueWriter) end_object() {
	if writer.pretty {
		writer.current_indent--
		if writer.has_value {
			writer.output << u8(`\n`)
			writer.write_indent()
		}
	}
	writer.output << u8(`}`)
}

// Called before every object key. The pretty formatter also writes a newline
// and the current indentation.
fn (mut writer ValueWriter) begin_object_key(first bool) {
	if !first {
		writer.output << u8(`,`)
	}
	if writer.pretty {
		writer.output << u8(`\n`)
		writer.write_indent()
	}
}

// Called after every object key. A colon must be written by this method or
// begin_object_value. Both source formatters use the default empty operation
// here and write their colon in begin_object_value.
fn (mut writer ValueWriter) end_object_key() {}

// Called before every object value. A colon is written by this method or
// end_object_key. PrettyFormatter follows it with one space.
fn (mut writer ValueWriter) begin_object_value() {
	writer.output << u8(`:`)
	if writer.pretty {
		writer.output << u8(` `)
	}
}

// Called after every object value. PrettyFormatter records its completed value.
fn (mut writer ValueWriter) end_object_value() {
	if writer.pretty {
		writer.has_value = true
	}
}

// src/ser.rs::indent writes the formatter's indent bytes once per level.
fn (mut writer ValueWriter) write_indent() {
	for _ in 0 .. writer.current_indent {
		writer.output << u8(` `)
		writer.output << u8(` `)
	}
}
