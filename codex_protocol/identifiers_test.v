module codex_protocol

import json2

struct IdentifierEnvelope {
	thread  ThreadId
	session SessionId
	item    ResponseItemId
}

// Integration checks of protocol/src/lib.rs's public identifier re-exports.
// Each concrete codec retains the source string wire format through V aliases.
fn test_identifier_reexports_preserve_string_formatting_and_nested_encoding() {
	text := '123e4567-e89b-12d3-a456-426614174000'
	thread_value := thread_id_from_string(&text) or { panic(err) }
	session := SessionId.from_thread_id(thread_value)
	prefix := 'msg'
	suffix := 'test'
	item := response_item_id_with_suffix(&prefix, &suffix)
	assert '${thread_value}' == text
	assert '${session}' == text
	assert '${item}' == 'msg_test'
	rollout := RolloutId(thread_value)
	assert '${rollout}' == text
	assert ResponseItemId.with_suffix(&prefix, &rollout).str() == 'msg_${text}'
	assert session.into_thread_id() == thread_value
	assert json2.encode(IdentifierEnvelope{
		thread:  thread_value
		session: session
		item:    item
	}) == '{"thread":"${text}","session":"${text}","item":"msg_test"}'
}

fn test_session_metadata_default_keeps_session_and_root_thread_id_equal() {
	meta := SessionMeta.default()
	assert meta.session_id.into_thread_id() == meta.id
	assert meta.id.str() != '00000000-0000-0000-0000-000000000000'
	assert meta.id.str()[14] == `7`
}

fn test_root_thread_constructor_preserves_uuid_validation_without_trimming() {
	for text in ['legacy-id', ' 123e4567-e89b-12d3-a456-426614174000',
		'123e4567-e89b-12d3-a456-426614174000 '] {
		if _ := thread_id_from_string(&text) {
			assert false, text
		}
	}
}
