module serde_json

// Source: serde_json 1.0.149 src/de.rs::ignore_value and ignore_integer/
// ignore_decimal/ignore_exponent. The original explicit enclosing-frame stack
// validates ignored data without number conversion or recursive calls.
fn (mut parser Parser) ignore_value() ! {
	mut scratch := []u8{}
	mut enclosing := ?u8(none)
	for {
		parser.skip_space()
		if parser.position == parser.text.len { return parser.peek_fail(.eof_while_parsing_value) }
		peek := parser.peek_byte()
		mut new_frame := ?u8(none)
		match peek {
			`n` {
				parser.position++
				parser.parse_ident('ull')!
			}
			`t` {
				parser.position++
				parser.parse_ident('rue')!
			}
			`f` {
				parser.position++
				parser.parse_ident('alse')!
			}
			`-` {
				parser.position++
				parser.ignore_integer()!
			}
			`"` { parser.ignore_string()! }
			`[`, `{` {
				if frame := enclosing { scratch << frame }
				enclosing = none
				parser.position++
				new_frame = peek
			}
			else {
				if peek < `0` || peek > `9` { return parser.peek_fail(.expected_some_value) }
				parser.ignore_integer()!
			}
		}
		mut frame := u8(0)
		mut accept_comma := false
		if current := new_frame {
			frame = current
		} else if current := enclosing {
			frame = current
			enclosing = none
			accept_comma = true
		} else if scratch.len > 0 {
			frame = scratch.pop()
			accept_comma = true
		} else {
			return
		}
		for {
			parser.skip_space()
			if parser.position == parser.text.len {
				return parser.peek_fail(if frame == `[` {
					ErrorCode.eof_while_parsing_list
				} else {
					ErrorCode.eof_while_parsing_object
				})
			}
			character := parser.peek_byte()
			if character == `,` && accept_comma {
				parser.position++
				break
			}
			if (character == `]` && frame == `[`) || (character == `}` && frame == `{`) {
				parser.position++
				if scratch.len == 0 { return }
				frame = scratch.pop()
				accept_comma = true
				continue
			}
			if accept_comma {
				return parser.peek_fail(if frame == `[` {
					ErrorCode.expected_list_comma_or_end
				} else {
					ErrorCode.expected_object_comma_or_end
				})
			}
			break
		}
		if frame == `{` {
			parser.skip_space()
			if parser.position == parser.text.len {
				return parser.peek_fail(.eof_while_parsing_object)
			}
			if parser.peek_byte() != `"` { return parser.peek_fail(.key_must_be_a_string) }
			parser.ignore_string()!
			parser.parse_object_colon()!
		}
		enclosing = frame
	}
}

// SliceRead::ignore_str + ignore_escape. Ignore Unicode code units without
// deciding whether their surrogate pairing is valid: IgnoredAny need not
// materialize UTF-8 strings.
fn (mut parser Parser) ignore_string() ! {
	if parser.peek_byte() != `"` { return parser.peek_fail(.expected_double_quote) }
	parser.position++
	for {
		for parser.position < parser.text.len && parser.peek_byte() >= 0x20
			&& parser.peek_byte() != `"` && parser.peek_byte() != `\\` {
			parser.position++
		}
		if parser.position == parser.text.len { return parser.fail(.eof_while_parsing_string) }
		match parser.peek_byte() {
			`"` {
				parser.position++
				return
			}
			`\\` {
				parser.position++
				if parser.position == parser.text.len {
					return parser.fail(.eof_while_parsing_string)
				}
				escape := parser.peek_byte()
				parser.position++
				if escape == `u` {
					// At this point we do not care if the codepoint is valid. We
					// only consume it, since the target type may ignore it.
					parser.hex_quad()!
				} else if escape !in [`"`, `\\`, `/`, `b`, `f`, `n`, `r`, `t`] {
					return parser.fail(.invalid_escape)
				}
			}
			else { return parser.fail(.control_character_while_parsing_string) }
		}
	}
}

fn (mut parser Parser) ignore_integer() ! {
	next := parser.peek_byte()
	if parser.position < parser.text.len { parser.position++ }
	if next == `0` {
		// There can be only one leading '0'.
		if parser.peek_byte() >= `0` && parser.peek_byte() <= `9` {
			return parser.peek_fail(.invalid_number)
		}
	} else if next >= `1` && next <= `9` {
		parser.ignore_digits()
	} else {
		return parser.fail(.invalid_number)
	}
	if parser.peek_byte() == `.` {
		parser.ignore_decimal()!
	} else if parser.peek_byte() in [`e`, `E`] {
		parser.ignore_exponent()!
	}
}

fn (mut parser Parser) ignore_decimal() ! {
	parser.position++
	start := parser.position
	parser.ignore_digits()
	if parser.position == start { return parser.peek_fail(.invalid_number) }
	if parser.peek_byte() in [`e`, `E`] { parser.ignore_exponent()! }
}

fn (mut parser Parser) ignore_exponent() ! {
	parser.position++
	if parser.peek_byte() in [`+`, `-`] { parser.position++ }
	// Make sure a digit follows the exponent place.
	next := parser.peek_byte()
	if parser.position < parser.text.len { parser.position++ }
	if next < `0` || next > `9` { return parser.fail(.invalid_number) }
	parser.ignore_digits()
}

fn (mut parser Parser) ignore_digits() {
	for parser.peek_byte() >= `0` && parser.peek_byte() <= `9` { parser.position++ }
}
