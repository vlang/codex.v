module serde_json

import encoding.utf8
import std_fmt

// Source: serde_json 1.0.149 src/de.rs::deserialize_any, SeqAccess, MapAccess,
// src/read.rs::StrRead/SliceRead, and src/value/de.rs::ValueVisitor at
// 4f6dbfac79647d032b0997b5ab73022340c6dab7. This specializes the generic
// reader/visitor calls to the concrete owned Value used by the V protocol.
// Raw field visitors below retain their separate duplicate-preserving boundary.

pub fn from_str(text &string) !Value {
	// Rust's &str input is guaranteed UTF-8. V strings can contain arbitrary
	// bytes, so establish that source precondition at this public boundary.
	if !utf8.validate(text.str, text.len) { return error('invalid unicode code point') }
	mut parser := Parser{ text: text }
	value := parser.parse_value()!
	parser.skip_space()
	if parser.position != text.len { return parser.peek_fail(.trailing_characters) }
	return value
}

fn (mut parser Parser) parse_value() !Value {
	parser.skip_space()
	if parser.position == parser.text.len { return parser.peek_fail(.eof_while_parsing_value) }
	peek := parser.peek_byte()
	match peek {
		`n` {
			parser.position++
			parser.parse_ident('ull')!
			return Value{}
		}
		`t` {
			parser.position++
			parser.parse_ident('rue')!
			return Value.boolean(true)
		}
		`f` {
			parser.position++
			parser.parse_ident('alse')!
			return Value.boolean(false)
		}
		`"` { return Value.string(parser.parse_string()!) }
		`[`, `{` {
			// check_recursion! decrements before consuming the opening delimiter,
			// and restores the remaining budget after the visitor returns.
			parser.depth++
			if parser.depth >= 128 { return parser.peek_fail(.recursion_limit_exceeded) }
			parser.position++
			value := if peek == `[` { parser.parse_array()! } else { parser.parse_object()! }
			parser.depth--
			return value
		}
		else {
			if peek != `-` && (peek < `0` || peek > `9`) {
				return parser.peek_fail(.expected_some_value)
			}
			number := parser.parse_number()!
			if parser.content {
				// ParserNumber::String invokes NumberDeserializer::visit_map;
				// ContentVisitor retains that map instead of recognizing a Number.
				if peek == `-` {
					if _ := parse_rust_i64(&number) { return Value{ kind: .number, text: number } }
				} else {
					if _ := parse_rust_u64(&number) { return Value{ kind: .number, text: number } }
				}
				return Value{ kind: .object, keys: [number_token], children: [Value.string(number)] }
			}
			return Value{ kind: .number, text: number }
		}
	}
}

const number_token = '$serde_json::private::Number'
const raw_value_token = '$serde_json::private::RawValue'

fn (mut parser Parser) parse_ident(expected string) ! {
	for character in expected {
		if parser.position == parser.text.len { return parser.fail(.eof_while_parsing_value) }
		actual := parser.peek_byte()
		parser.position++
		if actual != character { return parser.fail(.expected_some_ident) }
	}
}

fn (mut parser Parser) parse_array() !Value {
	mut values := []Value{}
	mut first := true
	for {
		parser.skip_space()
		if parser.position == parser.text.len { return parser.peek_fail(.eof_while_parsing_list) }
		peek := parser.peek_byte()
		if peek == `]` {
			parser.position++
			return Value.array_value(values)
		}
		if first {
			first = false
		} else if peek == `,` {
			parser.position++
			parser.skip_space()
			if parser.peek_byte() == `]` { return parser.peek_fail(.trailing_comma) }
			if parser.position == parser.text.len {
				return parser.peek_fail(.eof_while_parsing_value)
			}
		} else {
			return parser.peek_fail(.expected_list_comma_or_end)
		}
		values << parser.parse_value()!
	}
}

fn (mut parser Parser) parse_object() !Value {
	mut object := Value{ kind: .object }
	mut first := true
	for {
		parser.skip_space()
		if parser.position == parser.text.len { return parser.peek_fail(.eof_while_parsing_object) }
		peek := parser.peek_byte()
		if peek == `}` {
			parser.position++
			return object
		}
		is_first := first
		if first {
			first = false
			if peek != `"` { return parser.peek_fail(.key_must_be_a_string) }
		} else if peek == `,` {
			parser.position++
			parser.skip_space()
			if parser.position == parser.text.len {
				return parser.peek_fail(.eof_while_parsing_value)
			}
			if parser.peek_byte() == `}` { return parser.peek_fail(.trailing_comma) }
			if parser.peek_byte() != `"` { return parser.peek_fail(.key_must_be_a_string) }
		} else {
			return parser.peek_fail(.expected_object_comma_or_end)
		}
		key := parser.parse_string()!
		parser.parse_object_colon()!
		// ValueVisitor's first-key classifier recognizes these two source
		// private representations when arbitrary_precision/raw_value are enabled.
		// Serde's ContentVisitor treats them as ordinary keys.
		if is_first && !parser.content && key in [number_token, raw_value_token] {
			parser.skip_space()
			if parser.position == parser.text.len {
				return parser.peek_fail(.eof_while_parsing_value)
			}
			if parser.peek_byte() != `"` {
				expected := if key == number_token {
					'string containing a number'
				} else {
					'raw value'
				}
				return parser.peek_invalid_type(&expected)
			}
			text := parser.parse_string()!
			value := if key == number_token {
				number := Number.from_str(&text) or { return parser.custom_parse_error(&err) }
				Value.from_number(number)
			} else {
				from_str(&text) or { return parser.custom_parse_error(&err) }
			}
			parser.skip_space()
			if parser.position == parser.text.len {
				return parser.peek_fail(.eof_while_parsing_object)
			}
			if parser.peek_byte() == `,` { return parser.peek_fail(.trailing_comma) }
			if parser.peek_byte() != `}` { return parser.peek_fail(.trailing_characters) }
			parser.position++
			return value
		}
		value := parser.parse_value()!
		if parser.content {
			// Serde ContentVisitor stores a Vec of pairs, including duplicates.
			// The same private arrays can retain that intermediate ordered list;
			// ValueVisitor alone applies Map's replacement semantics.
			object.keys << key
			object.children << value
		} else {
			object.insert_backend_banner_entry(key, value)
		}
	}
}

fn (mut parser Parser) parse_object_colon() ! {
	parser.skip_space()
	if parser.position == parser.text.len { return parser.peek_fail(.eof_while_parsing_object) }
	if parser.peek_byte() != `:` { return parser.peek_fail(.expected_colon) }
	parser.position++
}

// SliceRead::parse_str_bytes scans to ASCII escapes. The source borrowed
// fast path and scratch-buffer path both become owned strings because Value
// owns its String and V cannot return Rust's borrowed string slice.
fn (mut parser Parser) parse_string() !string {
	if parser.position == parser.text.len { return parser.fail(.eof_while_parsing_string) }
	if parser.peek_byte() != `"` { return parser.peek_fail(.expected_double_quote) }
	parser.position++
	mut scratch := []u8{}
	mut start := parser.position
	for {
		for parser.position < parser.text.len && parser.peek_byte() != `"`
			&& parser.peek_byte() != `\\` && parser.peek_byte() >= 0x20 {
			parser.position++
		}
		if parser.position == parser.text.len { return parser.fail(.eof_while_parsing_string) }
		match parser.peek_byte() {
			`"` {
				if scratch.len == 0 {
					borrowed := (*parser.text)[start..parser.position]
					parser.position++
					if parser.slice_input && !utf8.validate(borrowed.str, borrowed.len) {
						return parser.fail(.invalid_unicode_code_point)
					}
					return borrowed
				}
				for index in start .. parser.position { scratch << (*parser.text)[index] }
				parser.position++
				if parser.slice_input && !utf8.validate(scratch.data, scratch.len) {
					return parser.fail(.invalid_unicode_code_point)
				}
				return scratch.bytestr()
			}
			`\\` {
				for index in start .. parser.position { scratch << (*parser.text)[index] }
				parser.position++
				parser.parse_escape(mut scratch)!
				start = parser.position
			}
			else {
				parser.position++
				return parser.fail(.control_character_while_parsing_string)
			}
		}
	}
	return error('unreachable string parser state')
}

// Parses a JSON escape sequence and appends it into the scratch space.
// Assumes the previous byte read was a backslash.
fn (mut parser Parser) parse_escape(mut scratch []u8) ! {
	if parser.position == parser.text.len { return parser.fail(.eof_while_parsing_string) }
	character := parser.peek_byte()
	parser.position++
	match character {
		`"`, `\\`, `/` { scratch << character }
		`b` { scratch << u8(8) }
		`f` { scratch << u8(12) }
		`n` { scratch << u8(10) }
		`r` { scratch << u8(13) }
		`t` { scratch << u8(9) }
		`u` { parser.parse_unicode_escape(mut scratch)! }
		else { return parser.fail(.invalid_escape) }
	}
}

// Parses a JSON Unicode escape and appends it into scratch. Assumes the
// backslash and u have just been read. This is the source validate=true path.
fn (mut parser Parser) parse_unicode_escape(mut scratch []u8) ! {
	n := parser.hex_quad()!
	// Non-BMP characters are encoded as two UTF-16 hex escapes. UTF-8 strings
	// require paired surrogates; the source byte-string path is a separate API.
	if n >= 0xdc00 && n <= 0xdfff {
		// XXX: This is actually a trailing surrogate.
		return parser.fail(.lone_leading_surrogate_in_hex_escape)
	}
	if n < 0xd800 || n > 0xdbff {
		// Every u16 outside the surrogate ranges is a legal character.
		push_wtf8_codepoint(n, mut scratch)
		return
	}
	// n is a leading surrogate; expect a trailing surrogate.
	for expected in [u8(`\\`), `u`] {
		if parser.position == parser.text.len { return parser.fail(.eof_while_parsing_string) }
		character := parser.peek_byte()
		parser.position++
		if character != expected { return parser.fail(.unexpected_end_of_hex_escape) }
	}
	n2 := parser.hex_quad()!
	if n2 < 0xdc00 || n2 > 0xdfff { return parser.fail(.lone_leading_surrogate_in_hex_escape) }
	// U+10000..=U+10FFFF is always a valid codepoint.
	codepoint := (((n - 0xd800) << 10) | (n2 - 0xdc00)) + 0x10000
	push_wtf8_codepoint(codepoint, mut scratch)
}

fn (mut parser Parser) hex_quad() !u32 {
	if parser.text.len - parser.position < 4 {
		parser.position = parser.text.len
		return parser.fail(.eof_while_parsing_string)
	}
	start := parser.position
	parser.position += 4
	mut value := u32(0)
	for index in start .. start + 4 {
		character := (*parser.text)[index]
		digit := if character >= `0` && character <= `9` {
			u32(character - `0`)
		} else if character >= `a` && character <= `f` {
			u32(character - `a` + 10)
		} else if character >= `A` && character <= `F` {
			u32(character - `A` + 10)
		} else {
			return parser.fail(.invalid_escape)
		}
		value = value << 4 | digit
	}
	return value
}

// Adds a WTF-8 codepoint to the end of a buffer. The source uses reserved
// uninitialized slots; safe V appends write the same bytes and update length.
fn push_wtf8_codepoint(n u32, mut scratch []u8) {
	if n < 0x80 {
		scratch << u8(n)
		return
	}
	if n <= 0x7ff {
		scratch << u8((n >> 6) & 0x1f) | u8(0xc0)
	} else if n <= 0xffff {
		scratch << u8((n >> 12) & 0x0f) | u8(0xe0)
		scratch << u8((n >> 6) & 0x3f) | u8(0x80)
	} else {
		scratch << u8((n >> 18) & 7) | u8(0xf0)
		scratch << u8((n >> 12) & 0x3f) | u8(0x80)
		scratch << u8((n >> 6) & 0x3f) | u8(0x80)
	}
	scratch << u8(n & 0x3f) | u8(0x80)
}

// src/de.rs::peek_invalid_type reads the scalar required by Unexpected and
// leaves an array/object opening delimiter unconsumed. ParserNumber::String
// reports Other("number") under arbitrary_precision, not a rounded float.
fn (mut parser Parser) peek_invalid_type(expected &string) IError {
	first := parser.peek_byte()
	mut unexpected := ''
	match first {
		`n` {
			parser.position++
			parser.parse_ident('ull') or { return err }
			unexpected = 'null'
		}
		`t` {
			parser.position++
			parser.parse_ident('rue') or { return err }
			unexpected = 'boolean `true`'
		}
		`f` {
			parser.position++
			parser.parse_ident('alse') or { return err }
			unexpected = 'boolean `false`'
		}
		`"` {
			text := parser.parse_string() or { return err }
			unexpected = 'string ${std_fmt.debug_string(&text)}'
		}
		`[` { unexpected = 'sequence' }
		`{` { unexpected = 'map' }
		else {
			if first != `-` && (first < `0` || first > `9`) {
				return parser.peek_fail(.expected_some_value)
			}
			number := parser.parse_number() or { return err }
			if first == `-` {
				if signed := parse_rust_i64(&number) {
					unexpected = 'integer `${signed}`'
				} else {
					unexpected = 'number'
				}
			} else {
				if unsigned := parse_rust_u64(&number) {
					unexpected = 'integer `${unsigned}`'
				} else {
					unexpected = 'number'
				}
			}
		}
	}
	return parser.data_error('invalid type: ${unexpected}, expected ${*expected}')
}
