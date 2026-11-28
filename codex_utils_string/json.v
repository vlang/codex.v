// JSON serialization helpers for output that must remain parseable as JSON
// while staying safe for ASCII-only transports.
module codex_utils_string

import io
import serde_json
import std_io
import strings

struct AsciiJsonFormatter {}

// V's strings.Builder aliases []u8, which cannot itself satisfy a mutable
// interface argument in a generic function. This owner supplies io.Writer.
struct AsciiJsonBuffer {
mut:
	bytes strings.Builder
}

fn (mut buffer AsciiJsonBuffer) write(bytes []u8) !int {
	return buffer.bytes.write(bytes)
}

// serde_json has no ensure_ascii flag; this formatter keeps its serializer
// in charge and only escapes non-ASCII string fragments.
fn (mut formatter AsciiJsonFormatter) write_string_fragment(mut writer io.Writer, fragment &string) ! {
	mut start := 0
	mut index := 0
	for ch in fragment.runes() {
		width := utf8_width(ch)
		if ch < 128 {
			index += width
			continue
		}
		if start < index {
			part := (*fragment)[start..index]
			ascii_json_write_all(mut writer, &part)!
		}
		if ch <= 0xffff {
			escape := '\\u${u32(ch):04x}'
			ascii_json_write_all(mut writer, &escape)!
		} else {
			value := u32(ch) - 0x10000
			high := 0xd800 + (value >> 10)
			low := 0xdc00 + (value & 0x3ff)
			escape := '\\u${high:04x}\\u${low:04x}'
			ascii_json_write_all(mut writer, &escape)!
		}
		index += width
		start = index
	}
	if start < fragment.len {
		part := (*fragment)[start..]
		ascii_json_write_all(mut writer, &part)!
	}
}

// Serialize JSON while escaping non-ASCII string content as \uXXXX.
//
// This is useful when JSON needs to remain parseable as JSON but must be
// carried through ASCII-safe transports such as HTTP headers.
pub fn to_ascii_json_string[T](value &T) !string {
	// The repository's typed serde adapter calls serialize_json instead of a
	// Rust Serialize derive. It retains custom serializers and their errors.
	// Escaping the resulting JSON is equivalent to formatting its fragments:
	// valid JSON contains non-ASCII scalar values only inside string tokens.
	serialized := serde_json.to_string(value)!
	mut buffer := AsciiJsonBuffer{ bytes: strings.new_builder(serialized.len) }
	mut formatter := AsciiJsonFormatter{}
	formatter.write_string_fragment(mut buffer, &serialized)!
	return buffer.bytes.str()
}

// io.Writer permits short writes, just like std::io::Write. V has no write_all
// helper; every write receives an owned byte array instead of a borrowed slice.
fn ascii_json_write_all(mut writer io.Writer, text &string) ! {
	mut offset := 0
	for offset < text.len {
		written := writer.write((*text)[offset..].bytes()) or {
			// Rust's write_all retries Interrupted without advancing the buffer.
			if err is std_io.Error && err.kind() == .interrupted {
				continue
			}
			return err
		}
		if written <= 0 || written > text.len - offset {
			return error('failed to write whole buffer')
		}
		offset += written
	}
}
