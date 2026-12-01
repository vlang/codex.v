module std_io

import strings

#include "@VMODROOT/std_io/native_error.h"

fn C.codex_io_error_kind(code int) int
fn C.codex_io_error_string(code int, buffer &char, length usize) int

fn native_error_kind(code int) ErrorKind {
	$if windows {
		return windows_console_error_kind(u32(code))
	} $else {
		// The header's indices are generated from this pinned ErrorKind order.
		return unsafe { ErrorKind(C.codex_io_error_kind(code)) }
	}
}

fn native_error_string(code int) string {
	$if windows {
		return windows_native_error_message(u32(code))
	} $else {
		// std/sys/io/error/unix.rs uses a 128-byte XSI strerror_r buffer and
		// panics on negative returns. Positive codes retain the written buffer.
		mut buffer := [128]u8{}
		if C.codex_io_error_string(code, &char(&buffer[0]), usize(buffer.len)) < 0 {
			panic('strerror_r failure')
		}
		mut length := 0
		for length < buffer.len && buffer[length] != 0 { length++ }
		// This is a borrowed view of stack storage, never a V-owned allocation.
		view := unsafe { (&buffer[0]).vstring_literal_with_len(length) }
		// The environment need not be UTF-8. Rust prefers a lossy description
		// over no diagnostic and converts the Cow into an owned String.
		return error_utf8_lossy_owned(&view)
	}
}

// String::from_utf8_lossy(...).into_owned, translated from Rust 1.95
// alloc/src/string.rs and core/src/str/lossy.rs::Utf8Chunks::next.
// The range counters stand for borrowed valid/invalid slices into the input.
fn error_utf8_lossy_owned(input &string) string {
	mut output := strings.new_builder(input.len)
	mut position := 0
	for position < input.len {
		start := position
		mut i := start
		mut valid_up_to := start
		for i < input.len {
			byte := (*input)[i]
			i++
			if byte < 128 {
				// Fast ASCII case avoids the UTF8_CHAR_WIDTH lookup.
			} else if byte >= 0xc2 && byte <= 0xdf {
				if error_utf8_safe_get(input, i) & 192 != 128 { break }
				i++
			} else if byte >= 0xe0 && byte <= 0xef {
				second := error_utf8_safe_get(input, i)
				if !((byte == 0xe0 && second >= 0xa0 && second <= 0xbf)
					|| (byte >= 0xe1 && byte <= 0xec && second >= 0x80 && second <= 0xbf)
					|| (byte == 0xed && second >= 0x80 && second <= 0x9f)
					|| (byte >= 0xee && byte <= 0xef && second >= 0x80 && second <= 0xbf)) {
					break
				}
				i++
				if error_utf8_safe_get(input, i) & 192 != 128 { break }
				i++
			} else if byte >= 0xf0 && byte <= 0xf4 {
				second := error_utf8_safe_get(input, i)
				if !((byte == 0xf0 && second >= 0x90 && second <= 0xbf)
					|| (byte >= 0xf1 && byte <= 0xf3 && second >= 0x80 && second <= 0xbf)
					|| (byte == 0xf4 && second >= 0x80 && second <= 0x8f)) {
					break
				}
				i++
				if error_utf8_safe_get(input, i) & 192 != 128 { break }
				i++
				if error_utf8_safe_get(input, i) & 192 != 128 { break }
				i++
			} else {
				break
			}
			valid_up_to = i
		}
		// i <= input.len and valid_up_to <= i. Bytes before valid_up_to
		// form valid UTF-8; the rest is exactly one invalid chunk.
		for index in start .. valid_up_to { output.write_u8((*input)[index]) }
		if i != valid_up_to { output.write_string('�') }
		position = i
	}
	return output.str()
}

fn error_utf8_safe_get(input &string, index int) u8 {
	return if index < input.len { (*input)[index] } else { u8(0) }
}
