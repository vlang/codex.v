module serde_json

import json2

// Original test fixtures from serde_json 1.0.149 tests/test.rs are kept in
// the repository. No test reads the source checkout at runtime.
struct SourceCase {
	input    string
	expected string
}

struct SourceCases {
	string_ok    []SourceCase
	string_error []SourceCase
	list_ok      []SourceCase
	list_error   []SourceCase
	object_ok    []SourceCase
	object_error []SourceCase
	number_ok    []SourceCase
	number_error []SourceCase
}

fn source_cases() SourceCases {
	return json2.decode[SourceCases]($embed_file('fixtures/value_source_cases.json').to_string()) or { panic(err) }
}

fn assert_value_errors(cases &[]SourceCase) {
	for index in 0 .. cases.len {
		pair := &(*cases)[index]
		if _ := from_str(&pair.input) {
			assert false, pair.input
		} else {
			assert err.msg() == pair.expected, '${pair.input}: ${err.msg()}'
		}
	}
}

fn assert_value_cases(cases &[]SourceCase) {
	for index in 0 .. cases.len {
		pair := &(*cases)[index]
		actual := from_str(&pair.input) or { panic(err) }
		expected := from_str(&pair.expected) or { panic(err) }
		assert actual.equals(&expected)
		assert actual.to_string() == pair.expected
	}
}

fn test_source_parse_string() {
	cases := source_cases()
	assert_value_errors(&cases.string_error)
	for index in 0 .. cases.string_ok.len {
		pair := &cases.string_ok[index]
		value := from_str(&pair.input) or { panic(err) }
		assert value.string_owned() or { panic(err) } == pair.expected
	}
	// All nine source SliceRead error fixtures, including invalid hex bytes.
	invalid := [
		[u8(`"`), 159, 146, 150, `"`],
		[u8(`"`), `\\`, `n`, 159, 146, 150, `"`],
		[u8(`"`), `\\`, `u`, 48, 48, 51],
		[u8(`"`), `\\`, `u`, 250, 48, 51, 48, `"`],
		[u8(`"`), `\\`, `u`, 48, 250, 51, 48, `"`],
		[u8(`"`), `\\`, `u`, 48, 48, 250, 48, `"`],
		[u8(`"`), `\\`, `u`, 48, 48, 51, 250, `"`],
		[u8(`"`), `\n`, `"`],
		[u8(`"`), 0x1f, `"`],
	]
	expected := [
		'invalid unicode code point at line 1 column 5',
		'invalid unicode code point at line 1 column 7',
		'EOF while parsing a string at line 1 column 6',
		'invalid escape at line 1 column 7',
		'invalid escape at line 1 column 7',
		'invalid escape at line 1 column 7',
		'invalid escape at line 1 column 7',
		'control character (\\u0000-\\u001F) found while parsing a string at line 2 column 0',
		'control character (\\u0000-\\u001F) found while parsing a string at line 1 column 2',
	]
	for index in 0 .. invalid.len {
		if _ := from_slice(&invalid[index]) {
			assert false
		} else {
			assert err.msg() == expected[index]
		}
	}
}

fn test_source_parse_list() {
	cases := source_cases()
	assert_value_errors(&cases.list_error)
	assert_value_cases(&cases.list_ok)
}

fn test_source_parse_object() {
	cases := source_cases()
	assert_value_errors(&cases.object_error)
	assert_value_cases(&cases.object_ok)
}

fn test_source_parse_number() {
	cases := source_cases()
	for index in 0 .. cases.number_ok.len {
		pair := &cases.number_ok[index]
		number := Number.from_str(&pair.input) or { panic(err) }
		assert number.to_string() == pair.expected
		value := from_str(&pair.input) or { panic(err) }
		assert value.to_string() == pair.expected
	}
	for index in 0 .. cases.number_error.len {
		pair := &cases.number_error[index]
		if _ := Number.from_str(&pair.input) {
			assert false
		} else {
			assert err.msg() == pair.expected
		}
	}
}

fn test_source_parse_trailing_whitespace() {
	for text in ['[1, 2] ', '[1, 2]\n', '[1, 2]\t', '[1, 2]\t \n'] {
		value := from_str(&text) or { panic(err) }
		assert value.to_string() == '[1,2]'
	}
}

fn test_source_multiline_errors() {
	text := '{\n  "foo":\n "bar"'
	if _ := from_str(&text) {
		assert false
	} else {
		assert err.msg() == 'EOF while parsing an object at line 3 column 6'
	}
}

fn test_source_stack_overflow() {
	brackets := '['.repeat(127) + ']'.repeat(127)
	_ = from_str(&brackets) or { panic(err) }
	too_deep := '['.repeat(129)
	if _ := from_str(&too_deep) {
		assert false
	} else {
		assert err.msg() == 'recursion limit exceeded at line 1 column 128'
	}
}

fn test_source_preserve_order() {
	text := '{"b":null,"a":null,"c":null}'
	value := from_str(&text) or { panic(err) }
	assert value.object_keys() or { panic('object') } == ['b', 'a', 'c']
}

fn test_source_raw_de_invalid_surrogates() {
	for text in ['"\\ud83c"', '"\\ud83c\\n"', '"\\ud83c "', '"\\udc01 "', '"\\ud83c\\ud83c"',
		'"\\ud83c\\u0061"', '"\\ud83c\\u0080"', '"\\ud83c\\uffff"'] {
		_ = raw_json_value(&text) or { panic(err) }
	}
	for text in ['"\\udc01\\!"', '"\\udc01\\u"'] {
		if _ := raw_json_value(&text) {
			assert false
		}
	}
}

fn test_source_raw_de_surrogate_pair() {
	text := '"\\ud83c\\udc00"'
	_ = raw_json_value(&text) or { panic(err) }
}
