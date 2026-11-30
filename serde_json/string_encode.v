module serde_json

// Source: serde_json 1.0.149 src/ser.rs::format_escaped_str_contents and
// Formatter::write_char_escape. An owned byte-vector writer supplies the
// String result; fragments are borrowed and copied into that writer.
pub fn quote_string(value &string) string {
	mut output := []u8{cap: value.len + 2}
	write_escaped_string(mut output, value)
	// String::from_utf8_unchecked moves its Vec in Rust. V's bytestr creates
	// an owned string copy; the borrowed input is retained in both languages.
	return output.bytestr()
}

// format_escaped_str writes its opening quote, all escaped string contents,
// and its closing quote into the same writer used by the surrounding value.
// CompactFormatter and PrettyFormatter share these string operations.
fn write_escaped_string(mut output []u8, value &string) {
	output << u8(`"`)
	mut start := 0
	mut index := 0
	for index < value.len {
		byte := (*value)[index]
		escape := json_escape[int(byte)]
		index++
		if escape == 0 { continue }
		// Safety in the source: fragments split only on ASCII, so every run
		// has UTF-8 boundaries. V performs safe indexed byte copies here.
		for offset in start .. index - 1 { output << (*value)[offset] }
		// Safety in the source: the escape table contains only the seven
		// named escapes and the ASCII-control marker. Its CharEscape dispatch
		// and write_char_escape are fused into these fixed byte writes.
		output << u8(`\\`)
		output << escape
		if escape == `u` {
			output << [u8(`0`), `0`, hex_digits[int(byte >> 4)], hex_digits[int(byte & 15)]]
		}
		start = index
	}
	// Safety in the source: the final run also begins on a UTF-8 boundary,
	// since every preceding split was at an ASCII escape.
	for offset in start .. value.len { output << (*value)[offset] }
	output << u8(`"`)
}

const hex_digits = '0123456789abcdef'

// Lookup table of escape sequences. A value of x at index i means byte i
// is escaped as backslash-x in JSON. Zero means the byte is not escaped.
const json_escape = [u8(117), 117, 117, 117, 117, 117, 117, 117, 98, 116, 110, 117, 102, 114, 117,
	117, 117, 117, 117, 117, 117, 117, 117, 117, 117, 117, 117, 117, 117, 117, 117, 117, 0, 0,
	34, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
	0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 92, 0,
	0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
	0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
	0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
	0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
	0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
	0, 0, 0, 0, 0, 0, 0]!
