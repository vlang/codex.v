module response_item_id

import uuid
import serde_json

// All five original tests from protocol/src/response_item_id_tests.rs.
fn test_creates_prefixed_uuid_v7_ids() {
	prefix := 'msg'
	id := ResponseItemId.new(&prefix)
	text := id.as_str()
	assert text.starts_with('msg_'), 'message prefix'
	suffix := (*text)[4..]
	parsed := uuid.Uuid.parse_str(&suffix) or { panic('UUID suffix: ${err}') }
	assert parsed.get_version() or { panic('missing UUID version') } == .sort_rand
}

fn test_creates_prefixed_ids_with_explicit_suffix() {
	prefix := 'msg'
	suffix := 'test'
	id := ResponseItemId.with_suffix(&prefix, &suffix)
	assert *id.as_str() == 'msg_test'
	assert id.str() == 'msg_test'
	assert id.into_string() == 'msg_test'
}

fn test_accepts_server_ids_verbatim() {
	id := ResponseItemId.from_server('legacy-id')
	assert *id.as_str() == 'legacy-id'
}

fn test_deserializes_arbitrary_ids_as_strings() {
	encoded := '"legacy-id"'
	id := ResponseItemId.deserialize_json(&encoded) or { panic(err) }
	assert *id.as_str() == 'legacy-id'
	assert id.serialize_json() or { panic(err) } == '"legacy-id"'
}

struct PrefixCase {
	value    string
	expected bool
}

fn test_recognizes_non_empty_prefix_and_suffix() {
	for fixture in [PrefixCase{'msg_test', true}, PrefixCase{'legacy-id', false},
		PrefixCase{'', false}, PrefixCase{'_test', false}, PrefixCase{'msg_', false}] {
		// V exposes this derived Deserialize as a JSON-input codec. Preserve the
		// source Value::String input and run it through that transparent visitor.
		value := serde_json.Value.string(fixture.value.clone())
		encoded := value.serialize_json() or { panic(err) }
		id := ResponseItemId.deserialize_json(&encoded) or { panic('ID should deserialize: ${err}') }
		assert id.is_prefixed() == fixture.expected, fixture.value
	}
}
