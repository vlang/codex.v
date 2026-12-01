module std_io

$if windows || test {
	import windows_sys.win32.foundation
}

$if windows {
	// Rust std's Windows error formatter borrows the loaded ntdll module.
	fn C.GetModuleHandleW(&u16) voidptr
}

// STUB: std::io::Error::last_os_error. Capture GetLastError before formatting so
// later Win32 calls cannot overwrite the failure; retain its full signed raw code.
pub fn Error.last_os_error() Error {
	$if windows || test {
		code := foundation.get_last_error()
		message := windows_console_error_message(code)
		return Error.from_native(windows_console_error_kind(code), int(i32(code)), message)
	} $else {
		return Error.new(.unsupported, 'Windows console last_os_error boundary is unavailable on this platform')
	}
}

fn windows_console_error_message(code u32) string {
	$if test {
		return 'fixture Windows error ${code}'
	} $else {
		return windows_native_error_message(code)
	}
}

// Rust 1.95 std/sys/io/error/windows.rs, including HRESULT-encoded NTSTATUS,
// strict UTF-16 validation, fallback errors, and trailing ASCII whitespace removal.
// This function always uses the real OS, including in native Windows test builds.
fn windows_native_error_message(code u32) string {
	$if windows {
		mut error_number := code
		mut module := unsafe { voidptr(nil) }
		mut flags := u32(0x1000 | 0x0200)
		if error_number & u32(0x1000_0000) != 0 {
			ntdll := [u16(`N`), u16(`T`), u16(`D`), u16(`L`), u16(`L`), u16(`.`), u16(`D`), u16(`L`),
				u16(`L`), u16(0)]!
			module = C.GetModuleHandleW(&ntdll[0])
			if module != unsafe { nil } {
				error_number ^= u32(0x1000_0000)
				flags |= u32(0x0800)
			}
		}
		mut buffer := [2048]u16{}
		length := C.FormatMessageW(flags, module, error_number, 0, &buffer[0], u32(buffer.len), unsafe { nil })
		if length == 0 {
			format_error := int(i32(C.GetLastError()))
			return 'OS Error ${int(i32(error_number))} (FormatMessageW() returned error ${format_error})'
		}
		if !windows_console_valid_utf16(&buffer, int(length)) {
			return 'OS Error ${int(i32(error_number))} (FormatMessageW() returned invalid UTF-16)'
		}
		message := unsafe { string_from_wide2(&buffer[0], int(length)) }
		return message.trim_right(' \t\n\r\x0b\x0c')
	} $else {
		return 'Windows console API is unavailable on this platform'
	}
}

// String::from_utf16 rejects unpaired surrogates; V's Windows conversion
// accepts WTF-8, so validate the native buffer before producing an owned message.
fn windows_console_valid_utf16(buffer &[2048]u16, length int) bool {
	mut index := 0
	for index < length {
		unit := buffer[index]
		if unit >= 0xd800 && unit <= 0xdbff {
			if index + 1 == length || buffer[index + 1] < 0xdc00 || buffer[index + 1] > 0xdfff {
				return false
			}
			index += 2
		} else if unit >= 0xdc00 && unit <= 0xdfff {
			return false
		} else {
			index++
		}
	}
	return true
}
