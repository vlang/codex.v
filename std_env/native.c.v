module std_env

import std_ffi
import std_io
import std_iter
import std_path

#include "@VMODROOT/std_env/native.h"

$if !windows {
	#flag -pthread
}

fn C.codex_std_env_snapshot(context voidptr, push fn (voidptr, &char, usize, &char, usize))
fn C.codex_std_env_getenv(name &char, context voidptr, copy fn (voidptr, &char, usize)) int
fn C.codex_std_env_current_exe(output &&u8, length &usize, error_code &i32, message &&char) int
fn C.codex_std_env_windows_snapshot(length &usize, error_code &i32) &u16
fn C.codex_std_env_windows_snapshot_free(base &u16)
fn C.codex_std_env_getenv_wide(name &u16, output &&u16, length &usize, error_code &i32) int
fn C.codex_std_env_current_exe_wide(output &&u16, length &usize, error_code &i32) int

struct NativeSnapshot {
mut:
	entries []OsVar
}

struct NativeValue {
mut:
	value string
}

fn native_vars_os() VarsOs {
	$if windows {
		mut length := usize(0)
		mut code := i32(0)
		base := C.codex_std_env_windows_snapshot(&length, &code)
		if base == unsafe { nil } {
			failure := std_io.Error.from_raw_os_error(int(code))
			panic('failure getting env string from OS: ${failure.msg()}')
		}
		defer { C.codex_std_env_windows_snapshot_free(base) }
		return VarsOs{ wide: copy_wide_buffer(base, length) }
	} $else {
		mut snapshot := NativeSnapshot{}
		// The callback runs synchronously under the native environment read
		// lock. Its stack context remains live and no environment pointer escapes.
		C.codex_std_env_snapshot(&snapshot, copy_native_environment_pair)
		return VarsOs{ entries: std_iter.owned_array(snapshot.entries).into_iter() }
	}
}

fn copy_native_environment_pair(raw voidptr, name &char, name_length usize, value &char, value_length usize) {
	// The C snapshot invokes this only while name/value are protected by its
	// read lock and raw points at the caller's live NativeSnapshot variable.
	unsafe {
		mut snapshot := &NativeSnapshot(raw)
		snapshot.entries << OsVar{
			name:  std_ffi.OsString.from(name.vstring_with_len(int(name_length)).clone())
			value: std_ffi.OsString.from(value.vstring_with_len(int(value_length)).clone())
		}
	}
}

fn copy_native_environment_value(raw voidptr, value &char, length usize) {
	// getenv's read lock protects value during the copy; raw is the caller's
	// live stack output. Its owned V string remains valid after the lock ends.
	unsafe {
		mut result := &NativeValue(raw)
		result.value = value.vstring_with_len(int(length)).clone()
	}
}

// Fetches the environment variable name from the current process. None means
// the variable is absent or another error occurred; names containing '=' or
// NUL may produce None. Native values are not checked for Unicode validity.
// This is the AsRef<OsStr> instantiation for a borrowed UTF-8 string.
pub fn var_os(name &string) ?std_ffi.OsString {
	if name.contains('\x00') { return none }
	$if windows {
		// Rust to_u16s allocates a terminated UTF-16 buffer here. V's borrowed
		// UTF-8 conversion supplies the same buffer for this string overload.
		wide := name.to_wide()
		defer { unsafe { free(wide) } }
		return get_wide_environment_value(wide)
	} $else {
		return get_unix_environment_value(name)
	}
}

// The native OsStr specialization retains arbitrary Unix bytes and Windows
// lone surrogates; it never converts a native key through lossy Unicode.
pub fn var_os_native(name &std_ffi.OsString) ?std_ffi.OsString {
	$if windows {
		mut wide := name.encode_wide() or { return none }
		for unit in wide { if unit == 0 { return none } }
		wide << u16(0)
		return get_wide_environment_value(wide.data)
	} $else {
		if name.bytes.contains('\x00') { return none }
		return get_unix_environment_value(&name.bytes)
	}
}

fn get_unix_environment_value(name &string) ?std_ffi.OsString {
	mut result := NativeValue{}
	found := C.codex_std_env_getenv(name.str, &result, copy_native_environment_value)
	if found == 0 { return none }
	return std_ffi.OsString.from(result.value)
}

fn get_wide_environment_value(name &u16) ?std_ffi.OsString {
	mut result := &u16(unsafe { nil })
	mut length := usize(0)
	mut code := i32(0)
	if C.codex_std_env_getenv_wide(name, &result, &length, &code) == 0 { return none }
	defer { unsafe { C.free(result) } }
	wide := copy_wide_buffer(result, length)
	return std_ffi.OsString.from_wide(&wide)
}

fn copy_wide_buffer(source &u16, length usize) []u16 {
	// The V array length and allocation byte count use native-sized int.
	if length > usize(max_int) / usize(sizeof(u16)) { panic('capacity overflow') }
	mut result := []u16{len: int(length)}
	// The native operation supplies length initialized code units; neither
	// source nor its OS/native owner escapes this bounded copy into V storage.
	unsafe {
		for index in 0 .. int(length) { result[index] = source[index] }
	}
	return result
}

// Returns the full filesystem path of the current running executable.
// If invoked through a symlink, a platform may return either the link or its
// target. If renamed while running, it may return the original loaded path.
// Acquiring the path can fail due to filesystem operations or syscall errors.
//
// The source warns that this result needs care in privileged programs. Some
// Unix implementations search user-controlled PATH/argv[0]; Linux hardlinks
// may let an attacker replace a returned path when fs.secure_hardlinks is off.
// These examples are not an exhaustive list of possible attacks.
pub fn current_exe() !std_path.PathBuf {
	$if windows {
		mut result := &u16(unsafe { nil })
		mut length := usize(0)
		mut code := i32(0)
		if C.codex_std_env_current_exe_wide(&result, &length, &code) == 0 {
			return std_io.Error.from_raw_os_error(int(code))
		}
		defer { unsafe { C.free(result) } }
		wide := copy_wide_buffer(result, length)
		path := std_ffi.OsString.from_wide(&wide)
		return std_path.PathBuf.from(path.bytes)
	} $else {
		mut result := &u8(unsafe { nil })
		mut length := usize(0)
		mut code := i32(0)
		mut message := &char(unsafe { nil })
		if C.codex_std_env_current_exe(&result, &length, &code, &message) == 0 {
			if message != unsafe { nil } {
				return std_io.Error.new(.uncategorized, unsafe { message.vstring().clone() })
			}
			return std_io.Error.from_raw_os_error(int(code))
		}
		defer { unsafe { C.free(result) } }
		// V's owned string reserves one extra byte for its trailing NUL.
		if length >= usize(max_int) { panic('capacity overflow') }
		// Native libc allocation and V's selected allocator have different
		// owners, so copy before freeing instead of exporting a dangling path.
		path := if length == 0 {
			''
		} else {
			unsafe { result.vstring_with_len(int(length)).clone() }
		}
		return std_path.PathBuf.from(path)
	}
}
