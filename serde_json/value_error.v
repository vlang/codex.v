module serde_json

// Translated from serde_json 1.0.149 src/error.rs. The parser's in-memory
// source has no I/O failure path; Category retains the source public cases.
pub enum Category {
	io
	syntax
	data
	eof
}

enum ErrorCode {
	message
	eof_while_parsing_list
	eof_while_parsing_object
	eof_while_parsing_string
	eof_while_parsing_value
	expected_colon
	expected_list_comma_or_end
	expected_object_comma_or_end
	expected_some_ident
	expected_some_value
	expected_double_quote
	invalid_escape
	invalid_number
	number_out_of_range
	invalid_unicode_code_point
	control_character_while_parsing_string
	key_must_be_a_string
	lone_leading_surrogate_in_hex_escape
	trailing_comma
	trailing_characters
	unexpected_end_of_hex_escape
	recursion_limit_exceeded
}

pub struct Error {
	error_code    ErrorCode
	message_text  string
	line_number   int
	column_number int
}

// One-based line number at which the error was detected.
pub fn (err &Error) line() int { return err.line_number }

// One-based column number at which the error was detected. A beginning-of-line
// EOF can have column zero, as in the source SliceRead position calculation.
pub fn (err &Error) column() int { return err.column_number }

pub fn (err &Error) classify() Category {
	return match err.error_code {
		.message { Category.data }
		.eof_while_parsing_list, .eof_while_parsing_object,
		.eof_while_parsing_string, .eof_while_parsing_value {
			Category.eof
		}
		else { Category.syntax }
	}
}

pub fn (err &Error) is_syntax() bool { return err.classify() == .syntax }

pub fn (err &Error) is_eof() bool { return err.classify() == .eof }

pub fn (err &Error) is_data() bool { return err.classify() == .data }

pub fn (err &Error) is_io() bool { return err.classify() == .io }

// V's IError boundary carries the source Display text and a typed category.
pub fn (err Error) code() int { return int(err.classify()) }

pub fn (err Error) msg() string {
	message := err.message()
	if err.line_number == 0 { return message }
	return '${message} at line ${err.line_number} column ${err.column_number}'
}

fn (err &Error) message() string {
	return match err.error_code {
		.message { err.message_text.clone() }
		.eof_while_parsing_list { 'EOF while parsing a list' }
		.eof_while_parsing_object { 'EOF while parsing an object' }
		.eof_while_parsing_string { 'EOF while parsing a string' }
		.eof_while_parsing_value { 'EOF while parsing a value' }
		.expected_colon { 'expected `:`' }
		.expected_list_comma_or_end { 'expected `,` or `]`' }
		.expected_object_comma_or_end { 'expected `,` or `}`' }
		.expected_some_ident { 'expected ident' }
		.expected_some_value { 'expected value' }
		.expected_double_quote { 'expected `"`' }
		.invalid_escape { 'invalid escape' }
		.invalid_number { 'invalid number' }
		.number_out_of_range { 'number out of range' }
		.invalid_unicode_code_point { 'invalid unicode code point' }
		.control_character_while_parsing_string {
			'control character (\\u0000-\\u001F) found while parsing a string'
		}
		.key_must_be_a_string { 'key must be a string' }
		.lone_leading_surrogate_in_hex_escape { 'lone leading surrogate in hex escape' }
		.trailing_comma { 'trailing comma' }
		.trailing_characters { 'trailing characters' }
		.unexpected_end_of_hex_escape { 'unexpected end of hex escape' }
		.recursion_limit_exceeded { 'recursion limit exceeded' }
	}
}

fn (parser &Parser) fail(code ErrorCode) Error { return parser.error_at(code, parser.position) }

fn (parser &Parser) peek_fail(code ErrorCode) Error {
	// Cap at input length if the most recent next() consumed the last byte.
	return parser.error_at(code, if parser.position < parser.text.len {
		parser.position + 1
	} else {
		parser.text.len
	})
}

// SliceRead::position_of_index counts newlines before the current line and
// subtracts the beginning of that line from the byte index. V uses the same
// byte scan in place of memchr; columns remain byte offsets, not rune offsets.
fn (parser &Parser) error_at(code ErrorCode, index int) Error {
	mut line := 1
	mut start_of_line := 0
	for offset in 0 .. index {
		if (*parser.text)[offset] == `\n` {
			line++
			start_of_line = offset + 1
		}
	}
	return Error{ error_code: code, line_number: line, column_number: index - start_of_line }
}

// ErrorCode::Message + Deserializer::fix_position, used by ValueVisitor's
// NumberFromString/BoxedFromString visitors. Data errors start at the reader's
// consumed position; a source error with its own location retains that location.
fn (parser &Parser) data_error(message string) Error {
	position := parser.error_at(.message, parser.position)
	return Error{
		error_code:    .message
		message_text:  message
		line_number:   position.line_number
		column_number: position.column_number
	}
}

fn (parser &Parser) custom_parse_error(err &IError) Error {
	if err is Error {
		// Error::custom formats an Error and parse_line_col extracts its own
		// location again. This typed specialization transfers those same fields
		// without the intermediate formatting/parsing allocation.
		if err.line_number != 0 {
			return Error{
				error_code:    .message
				message_text:  err.message()
				line_number:   err.line_number
				column_number: err.column_number
			}
		}
	}
	return parser.data_error(err.msg())
}
