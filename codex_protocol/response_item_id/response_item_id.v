module response_item_id

import serde_json
import encoding.utf8
import uuid

// Translated from protocol/src/response_item_id.rs at Codex
// 8e694e955ae02ca737230a5468c55d5847074072.
// A Responses API item ID. New IDs require an explicit prefix; deserialization
// remains permissive so legacy rollouts can still be read.
// Serde is transparent, JsonSchema uses String, and TS declares type = "string".
// Schema and TypeScript generator runtimes remain separate from the codec.
@[noinit]
pub struct ResponseItemId {
	value string
}

pub fn ResponseItemId.new(prefix &string) ResponseItemId {
	return ResponseItemId.with_suffix(prefix, uuid.Uuid.now_v7())
}

pub fn ResponseItemId.with_suffix[T](prefix &string, suffix T) ResponseItemId {
	display := response_item_display(&suffix)
	return ResponseItemId{ value: '${*prefix}_${display}' }
}

fn response_item_display[T](value &T) string {
	// Rust Display dereferences shared borrows. V's generic interpolation
	// instead prints pointer addresses or alias wrappers; explicitly dispatch
	// Display's str operation after dereferencing the shared argument. This
	// helper borrows throughout so a resource behind &T is never consumed.
	// Its owned V text is the format-view lifetime adaptation before assembly.
	$if T is $pointer {
		return response_item_display(*value)
	} $else $if T is string {
		return value.clone()
	} $else {
		return (*value).str()
	}
}

pub fn ResponseItemId.from_server(value string) ResponseItemId {
	return ResponseItemId{ value: value }
}

pub fn (id &ResponseItemId) as_str() &string {
	return &id.value
}

pub fn (id &ResponseItemId) is_prefixed() bool {
	if separator := id.value.index('_') {
		return separator != 0 && separator + 1 != id.value.len
	}
	return false
}

pub fn (id &ResponseItemId) deref() &string {
	return id.as_str()
}

pub fn (id &ResponseItemId) as_ref() &string {
	return id.as_str()
}

// Display's V string result owns the text at the source to_string boundary.
pub fn (id &ResponseItemId) str() string {
	return id.value.clone()
}

pub fn (id &ResponseItemId) display_fmt[F](mut formatter F) ! {
	formatter.write_str(id.as_str())!
}

pub fn (id ResponseItemId) into_string() string {
	return id.value
}

pub fn (id &ResponseItemId) clone() ResponseItemId {
	return ResponseItemId{ value: id.value.clone() }
}

pub fn (id &ResponseItemId) == (other &ResponseItemId) bool {
	return id.value == other.value
}

pub fn (id &ResponseItemId) < (other &ResponseItemId) bool {
	return id.value < other.value
}

pub fn (id &ResponseItemId) cmp(other &ResponseItemId) int {
	if id.value < other.value { return -1 }
	if id.value > other.value { return 1 }
	return 0
}

pub fn (id &ResponseItemId) partial_cmp(other &ResponseItemId) ?int {
	return id.cmp(other)
}

pub fn (id &ResponseItemId) hash[H](mut state H) {
	state.write_str(&id.value)
}

pub fn (id &ResponseItemId) debug_fmt[F](mut formatter F) ! {
	type_name := 'ResponseItemId'
	formatter.debug_tuple_field1_finish(&type_name, &id.value)!
}

pub fn (id &ResponseItemId) serialize_json() !string {
	return serde_json.quote_string(&id.value)
}

pub fn (id &ResponseItemId) to_json() string {
	return id.serialize_json() or { panic(err) }
}

pub fn ResponseItemId.deserialize_json(text &string) !ResponseItemId {
	value := serde_json.raw_json_value(text)!
	decoded := value.string_owned()!
	if !utf8.validate(decoded.str, decoded.len) { return error('invalid unicode code point') }
	return ResponseItemId.from_server(decoded)
}
