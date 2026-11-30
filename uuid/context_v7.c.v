module uuid

import math.unsigned

#include "@VMODROOT/uuid/context_v7_native.h"

fn C.codex_uuid_context_v7_lock(uint) voidptr
fn C.codex_uuid_context_v7_unlock()

fn (mut context SharedContextV7) generate_timestamp_sequence(seconds u64, nanos u32) (unsigned.Uint128, u64, u32) {
	// Rust's static Mutex<ContextV7>. The C boundary owns only static storage
	// and the native lock; every state transition remains in ContextV7's V code.
	mut value := unsafe { &ContextV7(C.codex_uuid_context_v7_lock(uint(sizeof(ContextV7)))) }
	defer { C.codex_uuid_context_v7_unlock() }
	if value == unsafe { nil } { panic('could not allocate UUID context') }
	return value.generate_timestamp_sequence(seconds, nanos)
}
