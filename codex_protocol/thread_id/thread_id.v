module thread_id

import math.unsigned
import encoding.utf8
import serde_json
import uuid

// Translated from protocol/src/thread_id.rs at Codex
// 8e694e955ae02ca737230a5468c55d5847074072.
// Identifier for a Codex thread.
//
// Codex-generated thread IDs are UUIDv7, and some use cases rely on that.
// The inline UUID preserves the source Clone, Copy, PartialEq, Eq, and Hash.
// V has no crate visibility; the UUID field exposes the source's pub(crate)
// conversion boundary across the thread_id and session_id modules.
// JsonSchema delegates to String and TS declares type = "string". The
// corresponding generator runtimes are separate from this runtime codec.
pub struct ThreadId {
pub:
	uuid uuid.Uuid = uuid.Uuid.now_v7()
}

// Identifier encoded in a rollout filename.
//
// Rollout IDs use the same UUID representation as thread IDs. Ordinary rollout
// files use the thread ID as their rollout ID; `thread/revert` creates a new
// rollout file with a distinct rollout ID while preserving the thread ID.
pub type RolloutId = ThreadId

// Alias interpolation in V needs an explicit Display forwarder.
pub fn (id RolloutId) str() string {
	return id.uuid.str()
}

pub fn ThreadId.new() ThreadId {
	return ThreadId{ uuid: uuid.Uuid.now_v7() }
}

// Construct an identifier from a UUID's 128-bit representation.
// V's allocation-free Uint128 supplies Rust's u128 scalar representation.
pub fn ThreadId.from_u128(value unsigned.Uint128) ThreadId {
	return ThreadId{ uuid: uuid.Uuid.from_u128(value) }
}

pub fn ThreadId.from_string(value &string) !ThreadId {
	return ThreadId{ uuid: uuid.Uuid.parse_str(value)! }
}

pub fn ThreadId.try_from_str(value &string) !ThreadId {
	return ThreadId.from_string(value)
}

pub fn ThreadId.try_from_string(value string) !ThreadId {
	return ThreadId.from_string(&value)
}

pub fn (id ThreadId) into_string() string {
	return id.str()
}

pub fn ThreadId.default() ThreadId {
	return ThreadId.new()
}

// Display's owned V result is the source's to_string allocation boundary.
pub fn (id ThreadId) str() string {
	return id.uuid.str()
}

pub fn (id ThreadId) display_fmt[F](mut formatter F) ! {
	text := id.uuid.str()
	formatter.write_str(&text)!
}

pub fn (id ThreadId) serialize_json() !string {
	text := id.uuid.str()
	return serde_json.quote_string(&text)
}

pub fn (id ThreadId) to_json() string {
	return id.serialize_json() or { panic(err) }
}

pub fn ThreadId.deserialize_json(text &string) !ThreadId {
	value := serde_json.raw_json_value(text)!
	decoded := value.string_owned()!
	if !utf8.validate(decoded.str, decoded.len) { return error('invalid unicode code point') }
	return ThreadId.from_string(&decoded)
}

pub fn ThreadId.schema_name() string {
	return 'ThreadId'.clone()
}

pub fn (id ThreadId) clone() ThreadId {
	return id
}

pub fn (id ThreadId) hash[H](mut state H) {
	id.uuid.hash(mut state)
}

pub fn (id ThreadId) debug_fmt[F](mut formatter F) ! {
	type_name := 'ThreadId'
	field_name := 'uuid'
	formatter.debug_struct_field1_finish(&type_name, &field_name, id.uuid)!
}

// Existing V callers use these module-qualified spellings of the same source
// associated constructors.
pub fn new() ThreadId {
	return ThreadId.new()
}

pub fn from_string(value &string) !ThreadId {
	return ThreadId.from_string(value)
}
