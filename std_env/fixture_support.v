module std_env

import std_ffi
import std_io

$if test {
	#include "@VMODROOT/std_env/test_native.h"

	fn C.codex_std_env_fixture_set(name &char, value &char, code &i32) int
	fn C.codex_std_env_fixture_remove(name &char, code &i32) int
	fn C.codex_std_env_fixture_set_wide(name &u16, value &u16, code &i32) int
	fn C.codex_std_env_fixture_remove_wide(name &u16, code &i32) int

	// The mutating platform functions are source translations used solely to
	// establish real native process state for the selected getters' tests.
	fn fixture_set_environment(name &std_ffi.OsString, value &std_ffi.OsString) ! {
		mut code := i32(0)
		$if windows {
			mut key := name.encode_wide()!
			mut val := value.encode_wide()!
			for unit in key {
				if unit == 0 {
					return std_io.Error.new(.invalid_input, 'strings passed to WinAPI cannot contain NULs')
				}
			}
			for unit in val {
				if unit == 0 {
					return std_io.Error.new(.invalid_input, 'strings passed to WinAPI cannot contain NULs')
				}
			}
			key << u16(0)
			val << u16(0)
			if C.codex_std_env_fixture_set_wide(key.data, val.data, &code) == 0 {
				return std_io.Error.from_raw_os_error(int(code))
			}
		} $else {
			if name.bytes.contains('\x00') || value.bytes.contains('\x00') {
				return std_io.Error.new(.invalid_input, 'file name contained an unexpected NUL byte')
			}
			if C.codex_std_env_fixture_set(name.bytes.str, value.bytes.str, &code) == 0 {
				return std_io.Error.from_raw_os_error(int(code))
			}
		}
	}

	fn fixture_remove_environment(name &std_ffi.OsString) ! {
		mut code := i32(0)
		$if windows {
			mut key := name.encode_wide()!
			for unit in key {
				if unit == 0 {
					return std_io.Error.new(.invalid_input, 'strings passed to WinAPI cannot contain NULs')
				}
			}
			key << u16(0)
			if C.codex_std_env_fixture_remove_wide(key.data, &code) == 0 {
				return std_io.Error.from_raw_os_error(int(code))
			}
		} $else {
			if name.bytes.contains('\x00') {
				return std_io.Error.new(.invalid_input, 'file name contained an unexpected NUL byte')
			}
			if C.codex_std_env_fixture_remove(name.bytes.str, &code) == 0 {
				return std_io.Error.from_raw_os_error(int(code))
			}
		}
	}

	fn owned_environment_fixture(value string) string {
		$if ownership ? {
			return value.to_owned()
		} $else {
			return value.clone()
		}
	}
}
