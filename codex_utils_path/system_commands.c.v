module codex_utils_path

import std_path
import dunce

$if windows {
	#flag windows -lshell32
	#flag windows -lole32
	#flag windows -luuid
	#include <windows.h>
	#include <shlobj.h>
	#include <knownfolders.h>
	#include "@VMODROOT/codex_utils_path/keyboard_modes_native.h"
} $else {
	#include <stdlib.h>
}

// Windows installation roots come from SHGetKnownFolderPath, never environment variables.
fn windows_installation_roots() []std_path.PathBuf {
	mut roots := []std_path.PathBuf{}
	$if windows {
		for index in 0 .. 3 {
			mut path := &u16(unsafe { nil })
			// SAFETY: the API writes a CoTaskMem-allocated, NUL-terminated UTF-16 path.
			if C.codex_keyboard_known_folder(i32(index), &path) != 0 || path == unsafe { nil } {
				continue
			}
			// SAFETY: success guarantees the string; free it after copying.
			directory := unsafe { string_from_wide(path) }
			C.CoTaskMemFree(path)
			view := std_path.Path.new(&directory)
			canonical := dunce.canonicalize(&view) or { continue }
			roots << canonical
		}
	}
	return roots
}

// STUB: narrow Windows KnownFolderPath FFI, keeping GUIDs out of V's type surface.
fn C.codex_keyboard_known_folder(index i32, path &&u16) i32

// STUB: Windows frees SHGetKnownFolderPath's COM allocation after copying.
fn C.CoTaskMemFree(path voidptr)
