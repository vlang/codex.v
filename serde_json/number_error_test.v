module serde_json

// Regressions derived from serde_json 1.0.149 src/de.rs's
// parse_any_signed_number, deserialize_number, peek_invalid_type, and
// fix_position at 4f6dbfac79647d032b0997b5ab73022340c6dab7. The expected
// category and byte position are part of those source error paths.
struct NumberErrorCase {
	input    string
	expected string
	category Category
	line     int = 1
	column   int
}

fn assert_number_error(err &IError, testcase &NumberErrorCase) {
	assert err.msg() == testcase.expected, '${testcase.input}: ${err.msg()}'
	if err is Error {
		assert err.classify() == testcase.category
		assert err.line() == testcase.line
		assert err.column() == testcase.column
	} else {
		assert false, 'expected serde_json.Error for ${testcase.input}'
	}
}

fn test_source_number_from_str_checks_remaining_input_before_scan_error() {
	cases := [
		NumberErrorCase{ input: '-x0', expected: 'invalid number at line 1 column 3', category: .syntax, column: 3 },
		NumberErrorCase{ input: '1eX0', expected: 'invalid number at line 1 column 4', category: .syntax, column: 4 },
		NumberErrorCase{ input: '-x', expected: 'invalid number at line 1 column 2', category: .syntax, column: 2 },
		NumberErrorCase{ input: '1eX', expected: 'invalid number at line 1 column 3', category: .syntax, column: 3 },
		NumberErrorCase{ input: '1.', expected: 'EOF while parsing a value at line 1 column 2', category: .eof, column: 2 },
		NumberErrorCase{ input: '1e', expected: 'EOF while parsing a value at line 1 column 2', category: .eof, column: 2 },
		NumberErrorCase{ input: '1 ', expected: 'invalid number at line 1 column 2', category: .syntax, column: 2 },
	]
	for index in 0 .. cases.len {
		testcase := &cases[index]
		if _ := Number.from_str(&testcase.input) {
			assert false, testcase.input
		} else {
			assert_number_error(&err, testcase)
		}
	}
}

fn test_source_typed_i64_invalid_types_keep_visitor_error_priority() {
	cases := [
		NumberErrorCase{ input: '[', expected: 'invalid type: sequence, expected i64 at line 1 column 0', category: .data, column: 0 },
		NumberErrorCase{ input: '{', expected: 'invalid type: map, expected i64 at line 1 column 0', category: .data, column: 0 },
		NumberErrorCase{ input: '\n  [', expected: 'invalid type: sequence, expected i64 at line 2 column 2', category: .data, line: 2, column: 2 },
		NumberErrorCase{ input: 'null trailing', expected: 'invalid type: null, expected i64 at line 1 column 4', category: .data, column: 4 },
		NumberErrorCase{ input: 'true trailing', expected: 'invalid type: boolean `true`, expected i64 at line 1 column 4', category: .data, column: 4 },
		NumberErrorCase{ input: 'false trailing', expected: 'invalid type: boolean `false`, expected i64 at line 1 column 5', category: .data, column: 5 },
		NumberErrorCase{ input: '"a\\n" trailing', expected: 'invalid type: string "a\\n", expected i64 at line 1 column 5', category: .data, column: 5 },
		NumberErrorCase{ input: 'nulx trailing', expected: 'expected ident at line 1 column 4', category: .syntax, column: 4 },
		NumberErrorCase{ input: '"', expected: 'EOF while parsing a string at line 1 column 1', category: .eof, column: 1 },
		NumberErrorCase{ input: '?', expected: 'expected value at line 1 column 1', category: .syntax, column: 1 },
	]
	for index in 0 .. cases.len {
		testcase := &cases[index]
		if _ := deserialize_i64(&testcase.input) {
			assert false, testcase.input
		} else {
			assert_number_error(&err, testcase)
		}
	}
}

fn test_source_typed_i64_numeric_visitor_errors_keep_consumed_position() {
	cases := [
		NumberErrorCase{ input: '18446744073709551615 trailing', expected: 'invalid value: integer `18446744073709551615`, expected i64 at line 1 column 20', category: .data, column: 20 },
		NumberErrorCase{ input: '-0 trailing', expected: 'invalid type: floating point `-0.0`, expected i64 at line 1 column 2', category: .data, column: 2 },
		NumberErrorCase{ input: '1.0 trailing', expected: 'invalid type: floating point `1.0`, expected i64 at line 1 column 3', category: .data, column: 3 },
		NumberErrorCase{ input: '1e2 trailing', expected: 'invalid type: floating point `100.0`, expected i64 at line 1 column 3', category: .data, column: 3 },
	]
	for index in 0 .. cases.len {
		testcase := &cases[index]
		if _ := deserialize_i64(&testcase.input) {
			assert false, testcase.input
		} else {
			assert_number_error(&err, testcase)
		}
	}
}

fn test_source_typed_u64_numeric_visitor_errors_keep_consumed_position() {
	cases := [
		NumberErrorCase{ input: '-1 trailing', expected: 'invalid value: integer `-1`, expected u64 at line 1 column 2', category: .data, column: 2 },
		NumberErrorCase{ input: '-9223372036854775808 trailing', expected: 'invalid value: integer `-9223372036854775808`, expected u64 at line 1 column 20', category: .data, column: 20 },
		NumberErrorCase{ input: '-0 trailing', expected: 'invalid type: floating point `-0.0`, expected u64 at line 1 column 2', category: .data, column: 2 },
		NumberErrorCase{ input: '1.0 trailing', expected: 'invalid type: floating point `1.0`, expected u64 at line 1 column 3', category: .data, column: 3 },
	]
	for index in 0 .. cases.len {
		testcase := &cases[index]
		if _ := deserialize_u64(&testcase.input) {
			assert false, testcase.input
		} else {
			assert_number_error(&err, testcase)
		}
	}
}

// Serde 1.0.228 private/de.rs::TaggedContentVisitor reads each non-tag value
// with ContentVisitor, whose visit_map buffers all entries. ValueVisitor's
// private Number/RawValue key classifier must not run at this boundary.
fn test_source_tagged_content_keeps_private_token_maps() {
	tag := 'type'
	for text in [
		'{"type":"add","content":"x","extra":{"$serde_json::private::Number":"not a number"}}',
		'{"type":"add","content":"x","extra":{"$serde_json::private::RawValue":"not JSON"}}',
	] {
		value := deserialize_tagged(&text, &tag) or { panic(err) }
		assert value.tag == 'add'
		assert !value.input.is_sequence
		assert value.input.fields.len == 2
		assert value.input.fields[0].name == 'content'
		assert value.input.fields[1].name == 'extra'
		assert value.input.fields[1].value.kind == .object
		assert value.input.fields[1].value.keys.len == 1
		assert value.input.fields[1].value.keys[0] in [number_token, raw_value_token]
		assert value.input.fields[1].value.children[0].is_string()
	}
	for text in [
		'["add",{"$serde_json::private::Number":"not a number"}]',
		'["add",{"$serde_json::private::RawValue":"not JSON"}]',
	] {
		value := deserialize_tagged(&text, &tag) or { panic(err) }
		assert value.tag == 'add'
		assert value.input.is_sequence
		assert value.input.sequence.len == 1
		assert value.input.sequence[0].kind == .object
		assert value.input.sequence[0].keys.len == 1
		assert value.input.sequence[0].keys[0] in [number_token, raw_value_token]
		assert value.input.sequence[0].children[0].is_string()
	}
}

fn test_source_content_preserves_duplicates_and_value_replaces_them() {
	text := '{"type":"add","extra":{"x":1,"x":2}}'
	tag := 'type'
	value := deserialize_tagged(&text, &tag) or { panic(err) }
	assert value.input.fields.len == 1
	assert value.input.fields[0].value.keys == ['x', 'x']
	assert value.input.fields[0].value.children.len == 2
	assert value.input.fields[0].value.children[0].as_i64() or { panic('integer') } == 1
	assert value.input.fields[0].value.children[1].as_i64() or { panic('integer') } == 2

	object := '{"x":1,"x":2}'
	content := deserialize_content_at_depth(&object, 0) or { panic(err) }
	assert content.keys == ['x', 'x']
	assert content.children.len == 2
	ordinary := from_str(&object) or { panic(err) }
	assert ordinary.keys == ['x']
	assert ordinary.children.len == 1
	assert ordinary.children[0].as_i64() or { panic('integer') } == 2
}

fn test_source_numeric_error_paths_keep_borrowed_input_reusable() {
	mut number := '-x0'
	mut integer := 'null trailing'
	$if ownership ? {
		number = number.to_owned()
		integer = integer.to_owned()
	}
	for _ in 0 .. 2 {
		if _ := Number.from_str(&number) {
			assert false
		} else {
			assert err.msg() == 'invalid number at line 1 column 3'
		}
		if _ := deserialize_i64(&integer) {
			assert false
		} else {
			assert err.msg() == 'invalid type: null, expected i64 at line 1 column 4'
		}
	}
	assert number == '-x0'
	assert integer == 'null trailing'
}
