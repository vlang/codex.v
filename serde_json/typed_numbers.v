module serde_json

// serde_json src/de.rs::deserialize_number/parse_integer and Serde's
// impl_deserialize_num!, specialized to the protocol's i64/u64 visitors.
// Typed visitors use the bounded parser even with arbitrary_precision.
enum ParsedNumberKind {
	signed
	unsigned
	floating
}

struct ParsedNumber {
	kind           ParsedNumberKind
	signed_value   i64
	unsigned_value u64
	float_value    f64
}

pub fn deserialize_i64(text &string) !i64 {
	expected := 'i64'
	return deserialize_i64_named(text, &expected)
}

pub fn deserialize_u64(text &string) !u64 {
	expected := 'u64'
	return deserialize_u64_named(text, &expected)
}

pub fn deserialize_i64_named(text &string, expected &string) !i64 {
	mut parser := Parser{ text: text, slice_input: true }
	number := parser.parse_typed_number(expected)!
	result := match number.kind {
		.signed { number.signed_value }
		.unsigned {
			if number.unsigned_value > u64(9223372036854775807) {
				return parser.data_error('invalid value: integer `${number.unsigned_value}`, expected ${*expected}')
			}
			i64(number.unsigned_value)
		}
		.floating {
			return parser.data_error('invalid type: floating point `${format_float(number.float_value)}`, expected ${*expected}')
		}
	}
	parser.skip_space()
	if parser.position != text.len { return parser.peek_fail(.trailing_characters) }
	return result
}

// Serde's numeric visitor macro checks TryFrom against the destination type.
// The u32/u64 specializations share that source unsigned visitor body here.
pub fn deserialize_u32(text &string) !u32 {
	expected := 'u32'
	return u32(deserialize_unsigned(text, &expected, u64(4294967295))!)
}

pub fn deserialize_u64_named(text &string, expected &string) !u64 {
	return deserialize_unsigned(text, expected, ~u64(0))
}

fn deserialize_unsigned(text &string, expected &string, maximum u64) !u64 {
	mut parser := Parser{ text: text, slice_input: true }
	number := parser.parse_typed_number(expected)!
	result := match number.kind {
		.unsigned {
			if number.unsigned_value > maximum {
				return parser.data_error('invalid value: integer `${number.unsigned_value}`, expected ${*expected}')
			}
			number.unsigned_value
		}
		.signed {
			if number.signed_value < 0 || u64(number.signed_value) > maximum {
				return parser.data_error('invalid value: integer `${number.signed_value}`, expected ${*expected}')
			}
			u64(number.signed_value)
		}
		.floating {
			return parser.data_error('invalid type: floating point `${format_float(number.float_value)}`, expected ${*expected}')
		}
	}
	parser.skip_space()
	if parser.position != text.len { return parser.peek_fail(.trailing_characters) }
	return result
}

fn (mut parser Parser) parse_typed_number(expected &string) !ParsedNumber {
	parser.skip_space()
	if parser.position == parser.text.len { return parser.peek_fail(.eof_while_parsing_value) }
	first := parser.peek_byte()
	if first == `-` {
		parser.position++
		return parser.parse_integer(false)
	}
	if first >= `0` && first <= `9` { return parser.parse_integer(true) }
	// deserialize_number invokes peek_invalid_type directly: a container is
	// rejected before consuming its opening delimiter, and a scalar visitor's
	// Data error precedes any trailing syntax. Its error retains this cursor.
	return parser.peek_invalid_type(expected)
}

fn (mut parser Parser) parse_integer(positive bool) !ParsedNumber {
	if parser.position == parser.text.len { return parser.fail(.eof_while_parsing_value) }
	next := parser.peek_byte()
	parser.position++
	if next == `0` {
		// There can be only one leading '0'.
		if parser.peek_byte() >= `0` && parser.peek_byte() <= `9` {
			return parser.peek_fail(.invalid_number)
		}
		return parser.parse_number_suffix(positive, 0)
	}
	if next < `1` || next > `9` { return parser.fail(.invalid_number) }
	mut significand := u64(next - `0`)
	for parser.peek_byte() >= `0` && parser.peek_byte() <= `9` {
		digit := u64(parser.peek_byte() - `0`)
		// Keep the number as u64 until overflow, then switch to f64 parsing.
		if significand > (~u64(0) - digit) / 10 {
			return ParsedNumber{ kind: .floating, float_value: parser.parse_long_integer(positive, significand)! }
		}
		parser.position++
		significand = significand * 10 + digit
	}
	return parser.parse_number_suffix(positive, significand)
}

fn (mut parser Parser) parse_number_suffix(positive bool, significand u64) !ParsedNumber {
	if parser.peek_byte() == `.` {
		return ParsedNumber{ kind: .floating, float_value: parser.parse_decimal(positive, significand, 0)! }
	}
	if parser.peek_byte() in [`e`, `E`] {
		return ParsedNumber{ kind: .floating, float_value: parser.parse_exponent(positive, significand, 0)! }
	}
	if positive { return ParsedNumber{ kind: .unsigned, unsigned_value: significand } }
	// Convert into a float if we underflow, or on -0. The source obtains this
	// through wrapping_neg; explicit bounds avoid signed overflow in generated C.
	if significand == 0 || significand > u64(9223372036854775808) {
		return ParsedNumber{ kind: .floating, float_value: -f64(significand) }
	}
	negative := if significand == u64(9223372036854775808) {
		i64(-9223372036854775807) - 1
	} else {
		-i64(significand)
	}
	return ParsedNumber{ kind: .signed, signed_value: negative }
}

fn (mut parser Parser) parse_decimal(positive bool, initial u64, exponent_before int) !f64 {
	parser.position++
	mut significand := initial
	mut exponent_after := 0
	for parser.peek_byte() >= `0` && parser.peek_byte() <= `9` {
		digit := u64(parser.peek_byte() - `0`)
		if significand > (~u64(0) - digit) / 10 {
			return parser.parse_decimal_overflow(positive, significand, exponent_before + exponent_after)
		}
		parser.position++
		significand = significand * 10 + digit
		exponent_after--
	}
	// Error if there is not at least one digit after the decimal point.
	if exponent_after == 0 {
		if parser.position < parser.text.len { return parser.peek_fail(.invalid_number) }
		return parser.peek_fail(.eof_while_parsing_value)
	}
	exponent := exponent_before + exponent_after
	if parser.peek_byte() in [`e`, `E`] {
		return parser.parse_exponent(positive, significand, exponent)
	}
	return f64_from_parts(positive, significand, i64(exponent)) or { return parser.fail(.number_out_of_range) }
}

fn (mut parser Parser) parse_exponent(positive bool, significand u64, starting_exp int) !f64 {
	parser.position++
	positive_exp := parser.peek_byte() != `-`
	if parser.peek_byte() in [`+`, `-`] { parser.position++ }
	if parser.position == parser.text.len { return parser.fail(.eof_while_parsing_value) }
	next := parser.peek_byte()
	parser.position++
	// Make sure a digit follows the exponent place.
	if next < `0` || next > `9` { return parser.fail(.invalid_number) }
	mut exponent := int(next - `0`)
	for parser.peek_byte() >= `0` && parser.peek_byte() <= `9` {
		digit := int(parser.peek_byte() - `0`)
		parser.position++
		if exponent > (2147483647 - digit) / 10 {
			return parser.parse_exponent_overflow(positive, significand == 0, positive_exp)
		}
		exponent = exponent * 10 + digit
	}
	// i32::saturating_add/sub from the source.
	mut final_exp := i64(starting_exp) + if positive_exp { i64(exponent) } else { -i64(exponent) }
	if final_exp > 2147483647 { final_exp = 2147483647 }
	if final_exp < -2147483648 { final_exp = -2147483648 }
	return f64_from_parts(positive, significand, final_exp) or { return parser.fail(.number_out_of_range) }
}

// This cold code should not be inlined into the hot decimal-parsing loop.
// The next multiply/add would overflow, so ignore all further digits.
fn (mut parser Parser) parse_decimal_overflow(positive bool, significand u64, exponent int) !f64 {
	parser.ignore_digits()
	if parser.peek_byte() in [`e`, `E`] {
		return parser.parse_exponent(positive, significand, exponent)
	}
	return f64_from_parts(positive, significand, i64(exponent)) or { return parser.fail(.number_out_of_range) }
}

fn (mut parser Parser) parse_long_integer(positive bool, significand u64) !f64 {
	mut exponent := 0
	for parser.peek_byte() >= `0` && parser.peek_byte() <= `9` {
		parser.position++
		// This could overflow if the integer is gigabytes long. The source
		// explicitly ignores that possibility; V strings have an int length.
		exponent++
	}
	if parser.peek_byte() == `.` { return parser.parse_decimal(positive, significand, exponent) }
	if parser.peek_byte() in [`e`, `E`] {
		return parser.parse_exponent(positive, significand, exponent)
	}
	return f64_from_parts(positive, significand, i64(exponent)) or { return parser.fail(.number_out_of_range) }
}

// This cold code should not be inlined into the hot exponent-parsing loop.
fn (mut parser Parser) parse_exponent_overflow(positive bool, zero_significand bool, positive_exp bool) !f64 {
	// Error instead of +/- infinity.
	if !zero_significand && positive_exp { return parser.fail(.number_out_of_range) }
	parser.ignore_digits()
	return if positive { f64(0) } else { -f64(0) }
}
