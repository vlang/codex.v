module std_fs

import os
import std_io
import std_path

#include "@VMODROOT/std_fs/path_utils_native.h"

// STUB: std::fs::DirBuilder's single native directory creation.
fn C.codex_path_mkdir(&char) i32
// STUB: std::io::ErrorKind cases represented by this dependency adapter.
fn C.codex_path_error_kind(i32) i32

// STUB: std::fs::read_link's Windows reparse-point boundary. The result owns
// UTF-8 bytes, matching the repository's native-path representation.
fn C.codex_path_readlink_windows(&char, &&u16) i32

// STUB: std::io::Error::from_raw_os_error for known native filesystem calls.
// Kinds not yet represented in std_io retain their native code as Other.
pub fn native_io_error(code i32) std_io.Error {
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

// STUB: DirBuilder::mkdir preserves native separators and its default 0777 mode.
fn create_directory(path &std_path.Path) ! {
	bytes := path.to_path_buf()
	if bytes.contains('\x00') {
		return std_io.Error.new(.invalid_input, 'path contains a NUL byte')
	}
	code := C.codex_path_mkdir(bytes.str)
	if code != 0 {
		return native_io_error(code)
	}
}

// STUB: std::fs::read_link preserves relative link targets and native Unix bytes.
pub fn read_link(path &std_path.Path) !std_path.PathBuf {
	bytes := path.to_path_buf()
	if bytes.contains('\x00') {
		return std_io.Error.new(.invalid_input, 'path contains a NUL byte')
	}
	$if windows {
		mut target := &u16(unsafe { nil })
		code := C.codex_path_readlink_windows(bytes.str, &target)
		if code == -1 {
			return std_io.Error.new(.other, 'Unsupported reparse point type')
		}
		if code != 0 {
			return native_io_error(code)
		}
		defer { unsafe { free(target) } }
		result := unsafe { string_from_wide(target) }
		return std_path.PathBuf.from(result)
	} $else {
		result := os.readlink(bytes) or { return native_io_error(i32(err.code())) }
		return std_path.PathBuf.from(result)
	}
}
