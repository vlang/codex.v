module std_ffi

import std_fmt
import strings

// OsStr's Debug uses core/str/lossy.rs::Debug on Unix and core/wtf8.rs::Debug on
// Windows. Valid Unicode spans use the existing Rust string Debug mapping;
// invalid Unix bytes are uppercase hex escapes, Windows surrogates are \u{...}.
pub fn (value &OsString) debug() string {
	mut result := strings.new_builder(value.bytes.len + 2)
	result.write_u8(`"`)
	mut index := 0
	mut start := 0
	for index < value.bytes.len {
		width := native_code_point_width(&value.bytes, index)
		is_surrogate := width == 3 && value.bytes[index] == 0xed && value.bytes[index + 1] >= 0xa0
		if width != 0 && !is_surrogate {
			index += width
			continue
		}
		if index > start {
			valid := value.bytes[start..index]
			escaped := std_fmt.debug_string(&valid)
			result.write_string(escaped[1..escaped.len - 1])
		}
		$if windows {
			if is_surrogate {
				code := (u32(value.bytes[index] & 0x0f) << 12) | (u32(value.bytes[index + 1] & 0x3f) << 6) | u32(value.bytes[index + 2] & 0x3f)
				result.write_string('\\u{${code:x}}')
				index += 3
			} else {
				result.write_string('\\x${value.bytes[index]:02X}')
				index++
			}
		} $else {
			// Broken parts of the native string are rendered as hex escapes.
			result.write_string('\\x${value.bytes[index]:02X}')
			index++
		}
		start = index
	}
	if start < value.bytes.len {
		valid := value.bytes[start..]
		escaped := std_fmt.debug_string(&valid)
		result.write_string(escaped[1..escaped.len - 1])
	}
	result.write_u8(`"`)
	return result.str()
}
