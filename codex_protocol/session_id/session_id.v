module session_id

import codex_protocol.thread_id
import encoding.utf8
import serde_json
import uuid

// Translated from protocol/src/session_id.rs at Codex
// 8e694e955ae02ca737230a5468c55d5847074072.
// The inline UUID retains Clone, Copy, PartialEq, Eq and Hash. V's public field
// maps the source pub(crate) conversion boundary between the identifier modules.
// JsonSchema delegates to String and TS declares type = "string"; generator
// runtimes are distinct from the concrete runtime serializer below.
pub struct SessionId {
pub:
	uuid uuid.Uuid = uuid.Uuid.now_v7()
}

pub fn SessionId.new() SessionId {
	return SessionId{ uuid: uuid.Uuid.now_v7() }
}

pub fn SessionId.from_string(value &string) !SessionId {
	return SessionId{ uuid: uuid.Uuid.parse_str(value)! }
}

pub fn SessionId.try_from_str(value &string) !SessionId {
	return SessionId.from_string(value)
}

pub fn SessionId.try_from_string(value string) !SessionId {
	return SessionId.from_string(&value)
}

pub fn (id SessionId) into_string() string {
	return id.str()
}

pub fn SessionId.from_thread_id(value thread_id.ThreadId) SessionId {
	return SessionId{ uuid: value.uuid }
}

pub fn (id SessionId) into_thread_id() thread_id.ThreadId {
	return thread_id.ThreadId{ uuid: id.uuid }
}

pub fn SessionId.default() SessionId {
	return SessionId.new()
}

pub fn (id SessionId) str() string {
	return id.uuid.str()
}

pub fn (id SessionId) display_fmt[F](mut formatter F) ! {
	text := id.uuid.str()
	formatter.write_str(&text)!
}

pub fn (id SessionId) serialize_json() !string {
	text := id.uuid.str()
	return serde_json.quote_string(&text)
}

pub fn (id SessionId) to_json() string {
	return id.serialize_json() or { panic(err) }
}

pub fn SessionId.deserialize_json(text &string) !SessionId {
	value := serde_json.raw_json_value(text)!
	decoded := value.string_owned()!
	if !utf8.validate(decoded.str, decoded.len) { return error('invalid unicode code point') }
	return SessionId.from_string(&decoded)
}

pub fn SessionId.schema_name() string {
	return 'SessionId'.clone()
}

pub fn (id SessionId) clone() SessionId {
	return id
}

pub fn (id SessionId) hash[H](mut state H) {
	id.uuid.hash(mut state)
}

pub fn (id SessionId) debug_fmt[F](mut formatter F) ! {
	type_name := 'SessionId'
	field_name := 'uuid'
	formatter.debug_struct_field1_finish(&type_name, &field_name, id.uuid)!
}
