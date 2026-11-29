module thread_id

import uuid

// Original test from protocol/src/thread_id.rs.
fn test_thread_id_default_is_not_zeroes() {
	id := ThreadId.default()
	assert id.uuid != uuid.Uuid.nil()
}
