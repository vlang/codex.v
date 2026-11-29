module session_id

import codex_protocol.thread_id
import uuid

// Original tests from protocol/src/session_id.rs.
fn test_session_id_default_is_not_zeroes() {
	id := SessionId.default()
	assert id.uuid != uuid.Uuid.nil()
}

fn test_converts_to_and_from_thread_id() {
	id := thread_id.ThreadId.new()
	session := SessionId.from_thread_id(id)
	assert session.into_thread_id() == id
}
