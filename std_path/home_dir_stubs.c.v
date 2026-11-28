module std_path

import os
import std_io

#include "@VMODROOT/std_path/home_dir_native.h"

// STUB: std::fs::canonicalize's native path resolution, used by PathBuf::canonicalize.
fn C.codex_home_dir_canonicalize(&char, &i32, &i32) &char

// STUB: release the temporary native allocation after copying into an owned V PathBuf.
fn C.codex_home_dir_free_canonical(&char)

// STUB: std::path::PathBuf's deref to Path::canonicalize. Resolve links strictly,
// retaining native errors instead of os.real_path's unchanged-input fallback.
// Windows native strings use UTF-8, matching the existing PathBuf boundary.
pub fn (path &PathBuf) canonicalize() !PathBuf {
	if path.bytes.contains('\x00') {
		return std_io.Error.new(.invalid_input, 'path contains a NUL byte')
	}
	mut code := i32(0)
	mut kind := i32(0)
	native := C.codex_home_dir_canonicalize(&char(path.bytes.str), &code, &kind)
	if native == unsafe { nil } {
		error_kind := match kind {
			1 { std_io.ErrorKind.not_found }
			2 { std_io.ErrorKind.invalid_input }
			3 { std_io.ErrorKind.permission_denied }
			else { std_io.ErrorKind.other }
		}
		return std_io.Error.from_native(error_kind, int(code), os.get_error_msg(int(code)))
	}
	bytes := unsafe { cstring_to_vstring(native) }
	C.codex_home_dir_free_canonical(native)
	return PathBuf.from(bytes)
}
