module std_ffi

// Rust alloc/wtf8/mod.rs::Wtf8Buf::from_wide, core/char/decode.rs::DecodeUtf16,
// and core/char/methods.rs::encode_utf8_raw at the pin in os_string's owner.
// These conversions are also executable on Unix so their lossless Windows
// representation can be tested without a Windows kernel.

// Creates a native string from potentially ill-formed UTF-16. This is lossless:
// encode_wide on the result returns the original code units.
pub fn OsString.from_wide(units &[]u16) OsString {
	return OsString.from_wide_range(units, 0, units.len)
}

// The same source &[u16] operation specialized to a borrowed subrange. V's
// normal array slicing clones; offsets retain Rust's borrow while converting
// directly into the new OsString owner.
pub fn OsString.from_wide_range(units &[]u16, start int, end int) OsString {
	if start < 0 || end < start || end > units.len {
		panic('UTF-16 slice index out of range')
	}
	mut bytes := []u8{cap: end - start}
	mut index := start
	for index < end {
		mut code := u32((*units)[index])
		index++
		if code >= 0xd800 && code <= 0xdbff && index < end {
			trail := u32((*units)[index])
			if trail >= 0xdc00 && trail <= 0xdfff {
				code = 0x10000 + ((code - 0xd800) << 10) + (trail - 0xdc00)
				index++
			}
		}
		// Surrogates are in the code-point range. Skip WTF-8 concatenation
		// checks: paired surrogates were already decoded above.
		append_code_point(mut bytes, code)
	}
	return OsString.from_vec(bytes)
}

// encode_utf8_raw also handles code points in the surrogate range. An owned V
// byte vector replaces Rust's fixed scratch array followed by extend_from_slice.
fn append_code_point(mut bytes []u8, code u32) {
	if code < 0x80 {
		bytes << u8(code)
	} else if code < 0x800 {
		bytes << u8((code >> 6) | 0xc0)
		bytes << u8((code & 0x3f) | 0x80)
	} else if code < 0x10000 {
		bytes << u8((code >> 12) | 0xe0)
		bytes << u8(((code >> 6) & 0x3f) | 0x80)
		bytes << u8((code & 0x3f) | 0x80)
	} else {
		bytes << u8((code >> 18) | 0xf0)
		bytes << u8(((code >> 12) & 0x3f) | 0x80)
		bytes << u8(((code >> 6) & 0x3f) | 0x80)
		bytes << u8((code & 0x3f) | 0x80)
	}
}

// Rust core/wtf8.rs::EncodeWide, specialized to collecting its iterator. Native
// Windows OsString invariants permit surrogate code points but not malformed
// WTF-8. V can also construct arbitrary byte strings, so reject that additional
// input at the FFI boundary instead of performing Rust's unchecked reads.
pub fn (value &OsString) encode_wide() ![]u16 {
	mut units := []u16{cap: value.bytes.len}
	mut index := 0
	for index < value.bytes.len {
		first := value.bytes[index]
		width := native_code_point_width(&value.bytes, index)
		if width == 0 {
			return error('invalid WTF-8 in native Windows string')
		}
		mut code := u32(first)
		if width > 1 {
			code = u32(first & u8(0x7f >> width))
			for offset in 1 .. width {
				code = (code << 6) | u32(value.bytes[index + offset] & 0x3f)
			}
		}
		index += width
		// core/char/methods.rs::encode_utf16_raw. Lone surrogates remain
		// one code unit; supplementary code points yield a surrogate pair.
		if code < 0x10000 {
			units << u16(code)
		} else {
			code -= 0x10000
			units << u16((code >> 10) | 0xd800)
			units << u16((code & 0x3ff) | 0xdc00)
		}
	}
	return units
}

// core/str/validations.rs UTF-8 byte ranges with WTF-8's surrogate allowance.
fn native_code_point_width(bytes &string, index int) int {
	first := (*bytes)[index]
	if first < 0x80 { return 1 }
	width := if first >= 0xc2 && first <= 0xdf {
		2
	} else if first >= 0xe0 && first <= 0xef {
		3
	} else if first >= 0xf0 && first <= 0xf4 {
		4
	} else {
		0
	}
	if width == 0 || index + width > bytes.len { return 0 }
	second := (*bytes)[index + 1]
	if second < 0x80 || second > 0xbf { return 0 }
	if first == 0xe0 && second < 0xa0 { return 0 }
	if first == 0xf0 && second < 0x90 { return 0 }
	if first == 0xf4 && second > 0x8f { return 0 }
	for offset in 2 .. width {
		if (*bytes)[index + offset] & 0xc0 != 0x80 { return 0 }
	}
	return width
}
