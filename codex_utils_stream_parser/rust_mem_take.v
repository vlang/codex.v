module codex_utils_stream_parser

// Direct translation of Rust 1.95.0's mem::take and inlined mem::replace:
// rust-lang/rust 59807616e1fa2540724bfbac14d7976d7e4a3860,
// library/core/src/mem/mod.rs.
// Copyright The Rust Project Contributors. MIT license: LICENSE-RUST-MIT.
//
// Moves the referenced value out, replacing it with its empty/default value.
// Neither value is dropped. Ordinary V assignment drops the old field under
// -ownership, so the source read_via_copy/write_via_move intrinsics must remain
// non-dropping copies here as well.
fn take_stream_value[T](mut dest T) T {
	// It may be tempting to use swap to avoid unsafe here. Don't!
	// The source implementation uses two copies; swap requires at least three.
	mut result := T{}
	replacement := T{}
	// SAFETY: We read from dest but directly write replacement into it
	// afterwards, such that the old value is not duplicated. Nothing is
	// dropped and nothing here can panic. Both references address live T values.
	unsafe {
		vmemcpy(&result, &dest, sizeof(T))
		vmemcpy(&dest, &replacement, sizeof(T))
	}
	return result
}
