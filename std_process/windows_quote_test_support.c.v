module std_process

import std_io

$if test {

	// The portable helpers are the same routines used by the native Windows
	// Command boundary. Including this header directly makes the upstream quoting
	// tests executable on Linux/macOS without replacing any Windows API.
	#include "@VMODROOT/std_process/native_windows.h"

	@[typedef]
	struct C.CodexWinBuf {
		data &u16
		len  usize
		cap  usize
	}

	fn C.cpw_encode_wide(text &char, len usize) C.CodexWinBuf
	fn C.cpw_free(buffer &C.CodexWinBuf)
	fn C.cpw_make_command_line(program &char, program_len usize, argv &&char, lengths &usize, raw &u8, force_quotes int, result &C.CodexWinBuf) int
	fn C.cpw_make_bat_command_line(script &u16, script_len usize, argv &&char, lengths &usize, raw &u8, force_quotes int, result &C.CodexWinBuf) int
	fn C.cpw_push_filename(base &C.CodexWinBuf, filename &C.CodexWinBuf) C.CodexWinBuf

	struct WindowsQuoteResult {
		units     []u16
		error_tag int
	}

	fn windows_take_wide_buffer_for_test(buffer &C.CodexWinBuf) []u16 {
		mut result := []u16{len: int(buffer.len)}
		// The C vector owns exactly buffer.len initialized UTF-16 units.
		// Copy them before releasing its allocation; no borrowed pointer escapes.
		for index in 0 .. result.len {
			result[index] = unsafe { buffer.data[index] }
		}
		C.cpw_free(buffer)
		return result
	}

	fn windows_command_line_for_test(program &string, arguments &[]string, raw &[]u8, force_quotes bool) WindowsQuoteResult {
		mut pointers := []&char{cap: arguments.len + 2}
		mut lengths := []usize{cap: arguments.len + 1}
		mut raw_flags := []u8{cap: arguments.len + 1}
		defer {
			drop_owned(pointers)
			drop_owned(lengths)
			drop_owned(raw_flags)
		}
		pointers << program.str
		lengths << usize(program.len)
		raw_flags << 0
		for index in 0 .. arguments.len {
			pointers << (*arguments)[index].str
			lengths << usize((*arguments)[index].len)
			raw_flags << if raw.len == 0 { u8(0) } else { (*raw)[index] }
		}
		pointers << &char(unsafe { nil })
		result := C.CodexWinBuf{}
		tag := C.cpw_make_command_line(program.str, usize(program.len), pointers.data,
			lengths.data, raw_flags.data, int(force_quotes), &result)
		return WindowsQuoteResult{
			units:     windows_take_wide_buffer_for_test(&result)
			error_tag: tag
		}
	}

	fn windows_batch_line_for_test(script &[]u16, arguments &[]string, raw &[]u8, force_quotes bool) WindowsQuoteResult {
		mut pointers := []&char{cap: arguments.len + 2}
		mut lengths := []usize{cap: arguments.len + 1}
		mut raw_flags := []u8{cap: arguments.len + 1}
		defer {
			drop_owned(pointers)
			drop_owned(lengths)
			drop_owned(raw_flags)
		}
		argv0 := ''
		pointers << argv0.str
		lengths << 0
		raw_flags << 0
		for index in 0 .. arguments.len {
			pointers << (*arguments)[index].str
			lengths << usize((*arguments)[index].len)
			raw_flags << if raw.len == 0 { u8(0) } else { (*raw)[index] }
		}
		pointers << &char(unsafe { nil })
		result := C.CodexWinBuf{}
		tag := C.cpw_make_bat_command_line(script.data, usize(script.len), pointers.data,
			lengths.data, raw_flags.data, int(force_quotes), &result)
		return WindowsQuoteResult{
			units:     windows_take_wide_buffer_for_test(&result)
			error_tag: tag
		}
	}

	fn windows_encode_wide_for_test(text &string) []u16 {
		buffer := C.cpw_encode_wide(text.str, usize(text.len))
		return windows_take_wide_buffer_for_test(&buffer)
	}

	fn windows_push_filename_for_test(base &string, filename &string) []u16 {
		left := C.cpw_encode_wide(base.str, usize(base.len))
		right := C.cpw_encode_wide(filename.str, usize(filename.len))
		result := C.cpw_push_filename(&left, &right)
		C.cpw_free(&right)
		C.cpw_free(&left)
		return windows_take_wide_buffer_for_test(&result)
	}

	$if windows {
		@[typedef]
		struct C.CodexWinError {
			code i32
			tag  i32
		}

		fn C.cpw_resolve_exe_paths(executable &char, executable_len usize, child_path &char, child_path_len usize, search_parent_paths int, program &C.CodexWinBuf) C.CodexWinError
		fn C.cpw_fixture_set_env(name &u16, value &u16) i32
		fn C.cpw_fixture_symlink(original &char, original_len usize, link &char, link_len usize) C.CodexWinError
		fn C.cpw_child_pipe(ours_readable int, inheritable int, ours_out &voidptr, theirs_out &voidptr) C.CodexWinError
		fn C.cpw_close(handle voidptr)
		fn C.cpw_sync_read(pipe voidptr, buffer &u8, len usize, read &usize) C.CodexWinError
		fn C.cpw_fixture_sync_write(pipe voidptr, buffer &u8, len usize, written &usize) C.CodexWinError

		fn windows_native_fixture_result(result C.CodexWinError) ! {
			if result.code != 0 || result.tag != 0 {
				return process_error(result.code, int(result.tag))
			}
		}

		fn windows_resolve_for_test(program &string, inherit_parent_paths bool, child_path &string, has_child_path bool) ![]u16 {
			child := if has_child_path { child_path.str } else { &char(unsafe { nil }) }
			buffer := C.CodexWinBuf{}
			result := C.cpw_resolve_exe_paths(program.str, usize(program.len), child,
				usize(child_path.len), int(inherit_parent_paths), &buffer)
			if result.code != 0 || result.tag != 0 {
				C.cpw_free(&buffer)
				return process_error(result.code, int(result.tag))
			}
			return windows_take_wide_buffer_for_test(&buffer)
		}

		fn windows_set_env_for_test(name &string, value &string) ! {
			mut key := windows_encode_wide_for_test(name)
			mut val := windows_encode_wide_for_test(value)
			defer {
				drop_owned(key)
				drop_owned(val)
			}
			for unit in key {
				if unit == 0 {
					return std_io.Error.from_static_message(.invalid_input, 'strings passed to WinAPI cannot contain NULs')
				}
			}
			for unit in val {
				if unit == 0 {
					return std_io.Error.from_static_message(.invalid_input, 'strings passed to WinAPI cannot contain NULs')
				}
			}
			key << u16(0)
			val << u16(0)
			code := C.cpw_fixture_set_env(key.data, val.data)
			if code != 0 { return std_io.Error.from_raw_os_error(code) }
		}

		fn windows_symlink_for_test(original &string, link &string) ! {
			result := C.cpw_fixture_symlink(original.str, usize(original.len), link.str, usize(link.len))
			windows_native_fixture_result(result)!
		}
	}
}
