module std_path

import os
import std_io

#include "@VMODROOT/std_path/absolute_path_native.h"
#include "@VMODROOT/std_fs/path_utils_native.h"

// STUB: Fallible std::env::current_dir, without V os.getwd's empty-string fallback.
fn C.codex_absolute_path_cwd(&i32) &char
// STUB: Matching allocator release for the current-directory boundary.
fn C.codex_absolute_path_free(&char)
// STUB: stat/lstat metadata file-type bits (regular, directory, symbolic link).
fn C.codex_absolute_path_type(&char, i32, &i32) i32
// STUB: Share native ErrorKind classification without a std_path/std_fs V import cycle.
fn C.codex_path_error_kind(i32) i32

// STUB: std::env::current_dir returns an owned native PathBuf and propagates errors.
pub fn current_dir() !PathBuf {
	mut code := i32(0)
	native := C.codex_absolute_path_cwd(&code)
	if native == unsafe { nil } { return absolute_path_native_error(code) }
	bytes := unsafe { cstring_to_vstring(native) }
	C.codex_absolute_path_free(native)
	return PathBuf.from(bytes)
}

// STUB: Convert native IO codes while retaining unclassified errors and their codes.
fn absolute_path_native_error(code i32) std_io.Error {
	kind := match C.codex_path_error_kind(code) {
		1 { std_io.ErrorKind.not_found }
		2 { std_io.ErrorKind.permission_denied }
		3 { std_io.ErrorKind.already_exists }
		4 { std_io.ErrorKind.interrupted }
		5 { std_io.ErrorKind.timed_out }
		6 { std_io.ErrorKind.unsupported }
		7 { std_io.ErrorKind.would_block }
		8 { std_io.ErrorKind.invalid_input }
		9 { std_io.ErrorKind.broken_pipe }
		else { std_io.ErrorKind.other }
	}
	return std_io.Error.from_native(kind, int(code), os.get_error_msg(int(code)))
}

// STUB: std::fs metadata bits, with NUL validation before passing native strings.
fn (path &Path) native_type(follow bool) !i32 {
	bytes := path.to_path_buf()
	if bytes.contains('\x00') {
		return std_io.Error.new(.invalid_input, 'path contains a NUL byte')
	}
	mut bits := i32(0)
	code := C.codex_absolute_path_type(bytes.str, i32(follow), &bits)
	if code != 0 { return absolute_path_native_error(code) }
	return bits
}

// STUB: Path::is_file follows links and accepts regular files, not devices/FIFOs.
pub fn (path &Path) is_file() bool {
	bits := path.native_type(true) or { return false }
	return bits & 1 != 0
}

// STUB: Path::is_dir follows links and returns false on any metadata error.
pub fn (path &Path) is_dir() bool {
	bits := path.native_type(true) or { return false }
	return bits & 2 != 0
}

// STUB: symlink_metadata(path).file_type().is_symlink(), preserving metadata errors.
pub fn (path &Path) symlink_metadata_is_symlink() !bool {
	bits := path.native_type(false)!
	return bits & 4 != 0
}
