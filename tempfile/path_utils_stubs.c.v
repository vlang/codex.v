module tempfile

import crypto.rand
import encoding.hex
import std_fs
import std_io
import std_path

#include "@VMODROOT/tempfile/path_utils_native.h"

// STUB: tempfile::NamedTempFile's native exclusive-create and rename owner.
fn C.codex_named_temp_create(&char, &i32) voidptr
// STUB: tempfile's Write::write_all preserves short writes and interruption.
fn C.codex_named_temp_write(voidptr, &u8, usize) i32
// STUB: tempfile::NamedTempFile::persist atomically replaces a destination.
fn C.codex_named_temp_persist(voidptr, &char) i32
// STUB: tempfile's Drop closes the file and removes only unpersisted temporary names.
fn C.codex_named_temp_close(voidptr)

// STUB: tempfile::NamedTempFile owns an exclusive temporary file. V callers
// defer close() to express the source's Drop on all successful/error paths.
pub struct NamedTempFile {
mut:
	native voidptr
}

// STUB: tempfile::NamedTempFile::new_in creates a randomized exclusive file
// inside its parent. POSIX mode 0600 and Windows CREATE_NEW prevent races.
pub fn NamedTempFile.new_in(parent &std_path.Path) !NamedTempFile {
	directory := absolute_temp_parent(parent)!
	directory_view := directory.as_path()
	for _ in 0 .. 128 {
		random := rand.bytes(16)!
		name := '.tmp' + hex.encode(random)
		path := directory_view.join(&name)
		mut code := i32(0)
		native := C.codex_named_temp_create(path.str, &code)
		if native != unsafe { nil } {
			return NamedTempFile{ native: native }
		}
		$if windows {
			if code == 80 || code == 183 {
				continue
			}
		} $else {
			if code == C.EEXIST {
				continue
			}
		}
		return temp_file_error(code)
	}
	return std_io.Error.new(.already_exists, 'could not create a unique temporary file')
}

// STUB: tempfile::util::create_helper makes its base absolute without resolving
// links or normalizing components, so later cleanup survives a changed cwd.
fn absolute_temp_parent(parent &std_path.Path) !std_path.PathBuf {
	bytes := parent.to_path_buf()
	if bytes.contains('\x00') {
		return std_io.Error.new(.invalid_input, 'path contains a NUL byte')
	}
	if parent.is_absolute() {
		return std_path.PathBuf.from(bytes)
	}
	cwd := std_path.current_dir()!
	cwd_view := cwd.as_path()
	return cwd_view.join_path(parent)
}

// STUB: std::io::Write::write_all borrows string bytes without consuming text.
pub fn (mut file NamedTempFile) write_all(text &string) ! {
	code := C.codex_named_temp_write(file.native, text.str, usize(text.len))
	if code != 0 {
		return temp_file_error(code)
	}
}

// STUB: tempfile::persist keeps the file owner until deferred close. On error,
// the temporary name stays owned and cleanup removes it, matching Rust's Drop.
pub fn (mut file NamedTempFile) persist(path &std_path.Path) ! {
	bytes := path.to_path_buf()
	if bytes.contains('\x00') {
		return std_io.Error.new(.invalid_input, 'path contains a NUL byte')
	}
	code := C.codex_named_temp_persist(file.native, bytes.str)
	if code != 0 {
		return temp_file_error(code)
	}
}

// STUB: explicit RAII cleanup is idempotent, including after successful persist.
pub fn (mut file NamedTempFile) close() {
	if file.native != unsafe { nil } {
		C.codex_named_temp_close(file.native)
		file.native = unsafe { nil }
	}
}

// STUB: std::io errors preserve represented kinds and their original native codes.
fn temp_file_error(code i32) std_io.Error {
	return std_fs.native_io_error(code)
}
