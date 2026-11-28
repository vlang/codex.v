module codex_utils_stream_parser

// Direct translation of Rust 1.95.0's core UTF-8 validation dependency:
// rust-lang/rust 59807616e1fa2540724bfbac14d7976d7e4a3860,
// library/core/src/str/validations.rs (run_utf8_validation, UTF8_CHAR_WIDTH,
// utf8_char_width) and error.rs (Utf8Error's fields and accessors).
// Copyright The Rust Project Contributors. MIT license: LICENSE-RUST-MIT.
//
// The source's const-evaluation path sets align to usize::MAX and uses its
// bytewise ASCII fallback. This translation selects that existing path;
// all multibyte validation branches and error offsets are unchanged.
// V array offsets are int. Result<(), Utf8Error> is represented by an optional
// error: none is the source's Ok(()), and a value is its Err(Utf8Error).

struct RustUtf8Error {
	valid_up_to int
	error_len   ?u8
}

// Returns the index in the given string up to which valid UTF-8 was verified.
// It is the maximum index such that from_utf8(&input[..index]) would return Ok(_).
fn (err RustUtf8Error) valid_prefix_len() int { return err.valid_up_to }

// None means the input ended unexpectedly, possibly between chunks of a valid
// code point. Some(len) is the invalid sequence length at valid_up_to.
fn (err RustUtf8Error) invalid_sequence_len() ?int {
	if len := err.error_len { return int(len) }
	return none
}

// Walks through v checking that it's a valid UTF-8 sequence,
// returning no error in that case, or the source Utf8Error if invalid.
fn rust_run_utf8_validation(v &[]u8) ?RustUtf8Error {
	mut index := 0
	len := v.len
	for index < len {
		old_offset := index
		first := (*v)[index]
		if first >= 128 {
			width := rust_utf8_char_width(first)
			// 2-byte encoding is for codepoints U+0080 to U+07FF
			//        first C2 80         last DF BF
			// 3-byte encoding is for codepoints U+0800 to U+FFFF
			//        first E0 A0 80      last EF BF BF
			//   excluding surrogate codepoints U+D800 to U+DFFF
			//              ED A0 80 to        ED BF BF
			// 4-byte encoding is for codepoints U+10000 to U+10FFFF
			//        first F0 90 80 80   last F4 8F BF BF
			//
			// Use the UTF-8 syntax from the RFC:
			// https://tools.ietf.org/html/rfc3629
			// UTF8-1 = %x00-7F
			// UTF8-2 = %xC2-DF UTF8-tail
			// UTF8-3 = %xE0 %xA0-BF UTF8-tail / %xE1-EC 2(UTF8-tail) /
			//          %xED %x80-9F UTF8-tail / %xEE-EF 2(UTF8-tail)
			// UTF8-4 = %xF0 %x90-BF 2(UTF8-tail) / %xF1-F3 3(UTF8-tail) /
			//          %xF4 %x80-8F 2(UTF8-tail)
			match width {
				2 {
					// Expansion of the source next! macro: advance, then reject
					// a missing byte as an incomplete sequence.
					index++
					if index >= len { return RustUtf8Error{ valid_up_to: old_offset } }
					if i8((*v)[index]) >= -64 {
						return RustUtf8Error{ valid_up_to: old_offset, error_len: u8(1) }
					}
				}
				3 {
					index++
					if index >= len { return RustUtf8Error{ valid_up_to: old_offset } }
					second := (*v)[index]
					if !((first == 0xe0 && second >= 0xa0 && second <= 0xbf)
						|| (first >= 0xe1 && first <= 0xec && second >= 0x80 && second <= 0xbf)
						|| (first == 0xed && second >= 0x80 && second <= 0x9f)
						|| (first >= 0xee && first <= 0xef && second >= 0x80 && second <= 0xbf)) {
						return RustUtf8Error{ valid_up_to: old_offset, error_len: u8(1) }
					}
					index++
					if index >= len { return RustUtf8Error{ valid_up_to: old_offset } }
					if i8((*v)[index]) >= -64 {
						return RustUtf8Error{ valid_up_to: old_offset, error_len: u8(2) }
					}
				}
				4 {
					index++
					if index >= len { return RustUtf8Error{ valid_up_to: old_offset } }
					second := (*v)[index]
					if !((first == 0xf0 && second >= 0x90 && second <= 0xbf)
						|| (first >= 0xf1 && first <= 0xf3 && second >= 0x80 && second <= 0xbf)
						|| (first == 0xf4 && second >= 0x80 && second <= 0x8f)) {
						return RustUtf8Error{ valid_up_to: old_offset, error_len: u8(1) }
					}
					index++
					if index >= len { return RustUtf8Error{ valid_up_to: old_offset } }
					if i8((*v)[index]) >= -64 {
						return RustUtf8Error{ valid_up_to: old_offset, error_len: u8(2) }
					}
					index++
					if index >= len { return RustUtf8Error{ valid_up_to: old_offset } }
					if i8((*v)[index]) >= -64 {
						return RustUtf8Error{ valid_up_to: old_offset, error_len: u8(3) }
					}
				}
				else { return RustUtf8Error{ valid_up_to: old_offset, error_len: u8(1) } }
			}
			index++
		} else {
			// The source's bytewise ASCII fallback when align == usize::MAX.
			index++
		}
	}
	return none
}

// https://tools.ietf.org/html/rfc3629
const rust_utf8_char_widths = [
	// 1  2  3  4  5  6  7  8  9  A  B  C  D  E  F
	u8(1),
	1,
	1,
	1,
	1,
	1,
	1,
	1,
	1,
	1,
	1,
	1,
	1,
	1,
	1,
	1, // 0
	1,
	1,
	1,
	1,
	1,
	1,
	1,
	1,
	1,
	1,
	1,
	1,
	1,
	1,
	1,
	1, // 1
	1,
	1,
	1,
	1,
	1,
	1,
	1,
	1,
	1,
	1,
	1,
	1,
	1,
	1,
	1,
	1, // 2
	1,
	1,
	1,
	1,
	1,
	1,
	1,
	1,
	1,
	1,
	1,
	1,
	1,
	1,
	1,
	1, // 3
	1,
	1,
	1,
	1,
	1,
	1,
	1,
	1,
	1,
	1,
	1,
	1,
	1,
	1,
	1,
	1, // 4
	1,
	1,
	1,
	1,
	1,
	1,
	1,
	1,
	1,
	1,
	1,
	1,
	1,
	1,
	1,
	1, // 5
	1,
	1,
	1,
	1,
	1,
	1,
	1,
	1,
	1,
	1,
	1,
	1,
	1,
	1,
	1,
	1, // 6
	1,
	1,
	1,
	1,
	1,
	1,
	1,
	1,
	1,
	1,
	1,
	1,
	1,
	1,
	1,
	1, // 7
	0,
	0,
	0,
	0,
	0,
	0,
	0,
	0,
	0,
	0,
	0,
	0,
	0,
	0,
	0,
	0, // 8
	0,
	0,
	0,
	0,
	0,
	0,
	0,
	0,
	0,
	0,
	0,
	0,
	0,
	0,
	0,
	0, // 9
	0,
	0,
	0,
	0,
	0,
	0,
	0,
	0,
	0,
	0,
	0,
	0,
	0,
	0,
	0,
	0, // A
	0,
	0,
	0,
	0,
	0,
	0,
	0,
	0,
	0,
	0,
	0,
	0,
	0,
	0,
	0,
	0, // B
	0,
	0,
	2,
	2,
	2,
	2,
	2,
	2,
	2,
	2,
	2,
	2,
	2,
	2,
	2,
	2, // C
	2,
	2,
	2,
	2,
	2,
	2,
	2,
	2,
	2,
	2,
	2,
	2,
	2,
	2,
	2,
	2, // D
	3,
	3,
	3,
	3,
	3,
	3,
	3,
	3,
	3,
	3,
	3,
	3,
	3,
	3,
	3,
	3, // E
	4,
	4,
	4,
	4,
	4,
	0,
	0,
	0,
	0,
	0,
	0,
	0,
	0,
	0,
	0,
	0, // F
]

// Given a first byte, determines how many bytes are in this UTF-8 character.
fn rust_utf8_char_width(byte u8) int { return int(rust_utf8_char_widths[int(byte)]) }
