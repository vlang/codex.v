module serde_json

// Source: serde_json 1.0.149 src/de.rs::parse_any_number and scan_* at
// 4f6dbfac79647d032b0997b5ab73022340c6dab7. Codex enables arbitrary_precision.
// This path preserves decimal digits instead of converting a JSON Value
// through f64. Concrete numeric Deserialize visitors have a separate path.
fn (mut parser Parser) parse_number() !string {
	positive := parser.peek_byte() != `-`
	mut buffer := []u8{cap: 16}
	if !positive {
		parser.position++
		buffer << u8(`-`)
	}
	parser.scan_integer(mut buffer)!
	text := buffer.bytestr()
	if positive {
		if unsigned := parse_rust_u64(&text) { return unsigned.str() }
	} else {
		if signed := parse_rust_i64(&text) { return signed.str() }
	}
	return text
}

fn (parser &Parser) peek_byte() u8 {
	return if parser.position < parser.text.len { (*parser.text)[parser.position] } else { 0 }
}

fn (mut parser Parser) scan_or_eof(mut buffer []u8) !u8 {
	if parser.position == parser.text.len { return parser.fail(.eof_while_parsing_value) }
	character := (*parser.text)[parser.position]
	parser.position++
	buffer << character
	return character
}

fn (mut parser Parser) scan_integer(mut buffer []u8) ! {
	character := parser.scan_or_eof(mut buffer)!
	if character == `0` {
		// There can be only one leading '0'.
		if parser.peek_byte() >= `0` && parser.peek_byte() <= `9` {
			return parser.peek_fail(.invalid_number)
		}
		parser.scan_number(mut buffer)!
	} else if character >= `1` && character <= `9` {
		for parser.peek_byte() >= `0` && parser.peek_byte() <= `9` {
			buffer << parser.peek_byte()
			parser.position++
		}
		parser.scan_number(mut buffer)!
	} else {
		return parser.fail(.invalid_number)
	}
}

fn (mut parser Parser) scan_number(mut buffer []u8) ! {
	match parser.peek_byte() {
		`.` { parser.scan_decimal(mut buffer)! }
		`e`, `E` { parser.scan_exponent(mut buffer)! }
		else {}
	}
}

fn (mut parser Parser) scan_decimal(mut buffer []u8) ! {
	parser.position++
	buffer << u8(`.`)
	mut at_least_one_digit := false
	for parser.peek_byte() >= `0` && parser.peek_byte() <= `9` {
		buffer << parser.peek_byte()
		parser.position++
		at_least_one_digit = true
	}
	if !at_least_one_digit {
		if parser.position < parser.text.len { return parser.peek_fail(.invalid_number) }
		return parser.peek_fail(.eof_while_parsing_value)
	}
	if parser.peek_byte() in [`e`, `E`] { parser.scan_exponent(mut buffer)! }
}

fn (mut parser Parser) scan_exponent(mut buffer []u8) ! {
	parser.position++
	buffer << u8(`e`)
	if parser.peek_byte() in [`+`, `-`] {
		buffer << parser.peek_byte()
		parser.position++
	} else {
		buffer << u8(`+`)
	}
	// Make sure a digit follows the exponent place.
	first := parser.scan_or_eof(mut buffer)!
	if first < `0` || first > `9` { return parser.fail(.invalid_number) }
	for parser.peek_byte() >= `0` && parser.peek_byte() <= `9` {
		buffer << parser.peek_byte()
		parser.position++
	}
}

// Number's FromStr calls parse_any_signed_number, which accepts no surrounding
// whitespace. JSON Value deserialization accepts JSON whitespace around a value.
pub fn Number.from_str(text &string) !Number {
	mut parser := Parser{ text: text }
	if text.len == 0 { return parser.peek_fail(.eof_while_parsing_value) }
	first := parser.peek_byte()
	if first != `-` && (first < `0` || first > `9`) { return parser.peek_fail(.invalid_number) }
	// parse_any_signed_number checks for remaining input before returning its
	// scan result. Even a failed scan is replaced by the later peek error when
	// an unconsumed byte remains. V's error branch preserves that same order.
	result := parser.parse_number() or {
		if parser.position != text.len { return parser.peek_fail(.invalid_number) }
		return err
	}
	if parser.position != text.len { return parser.peek_fail(.invalid_number) }
	return Number{ n: result }
}

pub fn Value.deserialize_json(text &string) !Value { return from_str(text) }

// JSON hook for embedding a typed Value; its private representation never
// becomes protocol wire fields.
pub fn (value &Value) to_json() string { return value.to_string() }

pub enum ContentNumberKind {
	not_number
	signed
	unsigned
	map
}

// Serde ContentVisitor receives ParserNumber's visitor call, before Value's
// Number representation erases the i64/u64 distinction. Arbitrary-precision
// NumberDeserializer is a map, as in serde_json src/number.rs::visit_any.
pub struct ContentNumber {
pub:
	kind           ContentNumberKind
	signed_value   i64
	unsigned_value u64
}

pub fn deserialize_content_number(text &string) !ContentNumber {
	mut parser := Parser{ text: text }
	parser.skip_space()
	first := parser.peek_byte()
	if first != `-` && (first < `0` || first > `9`) {
		_ = raw_json_value(text)!
		return ContentNumber{}
	}
	number := parser.parse_number()!
	parser.skip_space()
	if parser.position != text.len { return parser.peek_fail(.trailing_characters) }
	if first == `-` {
		if signed := parse_rust_i64(&number) {
			return ContentNumber{ kind: .signed, signed_value: signed }
		}
	} else {
		if unsigned := parse_rust_u64(&number) {
			return ContentNumber{ kind: .unsigned, unsigned_value: unsigned }
		}
	}
	return ContentNumber{ kind: .map }
}
