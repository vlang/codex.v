module codex_utils_absolute_path

import serde_json
import std_path

// Ensure this guard is held while deserializing `AbsolutePathBuf` values to
// provide a base path for resolving relative paths. Because this relies on
// thread-local storage, the deserialization must be single-threaded and
// occur on the same thread that created the guard.
//
// V's normal GC builds have no deterministic Drop: callers must `defer { guard.close() }`
// in the corresponding lexical scope. close is idempotent for ownership cleanup.
pub struct AbsolutePathBufGuard {
mut:
	active bool
}

pub fn AbsolutePathBufGuard.new(base &std_path.Path) AbsolutePathBufGuard {
	bytes := base.to_path_buf()
	set_guard_value(false, &bytes)
	return AbsolutePathBufGuard{ active: true }
}

// Resolves home-relative paths against `home_directory` during `operation`.
// The operation must complete synchronously on the current thread.
pub fn AbsolutePathBufGuard.with_home_directory[T](home_directory &std_path.Path, operation fn () T) T {
	previous := absolute_path_home()
	bytes := home_directory.to_path_buf()
	set_guard_value(true, &bytes)
	mut guard := HomeDirectoryGuard{ previous: previous, active: true }
	defer { guard.close() }
	return operation()
}

// V result types cannot be generic values. This companion preserves Rust's
// with_home_directory::<Result<T, E>> behavior, including restoration on errors.
pub fn AbsolutePathBufGuard.with_home_directory_result[T](home_directory &std_path.Path, operation fn () !T) !T {
	previous := absolute_path_home()
	bytes := home_directory.to_path_buf()
	set_guard_value(true, &bytes)
	mut guard := HomeDirectoryGuard{ previous: previous, active: true }
	defer { guard.close() }
	return operation()
}

// Drop for AbsolutePathBufGuard clears the base; nested base guards do not restore it.
pub fn (mut guard AbsolutePathBufGuard) close() {
	if guard.active {
		clear_guard_value(false)
		guard.active = false
	}
}

pub fn (mut guard AbsolutePathBufGuard) free() { guard.close() }

struct HomeDirectoryGuard {
	previous ?string
mut:
	active bool
}

// Drop for HomeDirectoryGuard restores the previously installed home directory.
fn (mut guard HomeDirectoryGuard) close() {
	if !guard.active { return }
	if previous := guard.previous {
		set_guard_value(true, &previous)
	} else {
		clear_guard_value(true)
	}
	guard.active = false
}

pub fn AbsolutePathBuf.deserialize_json(text &string) !AbsolutePathBuf {
	value := serde_json.raw_json_value(text)!
	bytes := value.string_owned()!
	if base := guard_value(false) { return resolve_path_against_base(&bytes, &base) }
	view := std_path.Path.new(&bytes)
	if view.is_absolute() { return AbsolutePathBuf.from_absolute_path(&view) }
	return error('AbsolutePathBuf deserialized without a base path')
}
