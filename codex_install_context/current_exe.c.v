module codex_install_context

import os
import std_path

$if macos {
	#include <mach-o/dyld.h>
	fn C._NSGetExecutablePath(&char, &u32) int
}

$if windows {
	#include <windows.h>
	fn C.GetModuleFileNameW(voidptr, &u16, u32) u32
}

// Adapt std::env::current_exe().ok() to a fallible owned native path. Linux,
// macOS and Windows use their executable APIs without os.executable's argv/PATH
// fallback, so failures retain the source's None behavior.
fn current_exe_path() ?std_path.PathBuf {
	$if linux || android {
		path := os.readlink('/proc/self/exe') or { return none }
		return std_path.PathBuf.from(path)
	} $else $if macos {
		mut size := u32(0)
		C._NSGetExecutablePath(unsafe { nil }, &size)
		if size == 0 { return none }
		mut buffer := []u8{len: int(size)}
		if C._NSGetExecutablePath(&char(buffer.data), &size) != 0 { return none }
		path := std_path.PathBuf.from(unsafe { cstring_to_vstring(&char(buffer.data)) })
		return path.canonicalize() or { none }
	} $else $if windows {
		mut size := u32(512)
		for {
			mut buffer := []u16{len: int(size)}
			length := C.GetModuleFileNameW(unsafe { nil }, unsafe { &buffer[0] }, size)
			if length == 0 { return none }
			if length < size {
				return std_path.PathBuf.from(unsafe { string_from_wide2(&buffer[0], int(length)) })
			}
			if size > u32(1073741823) { return none }
			size *= 2
		}
	} $else {
		// V supplies the platform's executable query on other supported hosts.
		path := os.executable()
		if path.len == 0 { return none }
		return std_path.PathBuf.from(path)
	}
}
