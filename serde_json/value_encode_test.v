module serde_json

import json2

// Value halves of the original test_encode_ok/test_pretty_encode_ok helpers
// and test_write_* tests in serde_json 1.0.149 tests/test.rs. Each tree below
// is constructed from the original input, independently of the golden output.
// Rust's generic Serialize-to-Value conversion is outside this specialization.
struct EncodeOutput {
	compact string
	pretty  string
}

struct EncodeSourceCases {
	lists   []EncodeOutput
	objects []EncodeOutput
}

fn encode_source_cases() EncodeSourceCases {
	return json2.decode[EncodeSourceCases]($embed_file('fixtures/value_encode_source_cases.json').to_string()) or {
		panic(err)
	}
}

fn assert_value_encoding(value &Value, compact &string, pretty &string) {
	assert to_string(value) or { panic(err) } == *compact
	assert to_string_pretty(value) or { panic(err) } == *pretty
}

fn test_source_write_null() {
	value := Value{}
	expected := 'null'
	assert_value_encoding(&value, &expected, &expected)
}

fn test_source_write_u64() {
	values := [u64(3), u64(18446744073709551615)]
	expected := ['3', '18446744073709551615']
	for index in 0 .. values.len {
		value := Value.from_number(Number.from_u64(values[index]))
		assert_value_encoding(&value, &expected[index], &expected[index])
	}
}

fn test_source_write_i64() {
	values := [i64(3), -2, -1234, i64(-9223372036854775807) - 1]
	expected := ['3', '-2', '-1234', '-9223372036854775808']
	for index in 0 .. values.len {
		value := Value.from_number(Number.from_i64(values[index]))
		assert_value_encoding(&value, &expected[index], &expected[index])
	}
}

fn test_source_write_f64() {
	values := [f64(3.0), 3.1, -1.5, 0.5, -1.7976931348623157e+308, 1.7976931348623157e+308,
		2.220446049250313e-16]
	expected := ['3.0', '3.1', '-1.5', '0.5', '-1.7976931348623157e+308', '1.7976931348623157e+308',
		'2.220446049250313e-16']
	for index in 0 .. values.len {
		value := Value.from_number(Number.from_f64(values[index]) or { panic('finite number') })
		assert_value_encoding(&value, &expected[index], &expected[index])
	}
}

fn test_source_write_str() {
	values := ['', 'foo']
	expected := ['""', '"foo"']
	for index in 0 .. values.len {
		// value::Serializer::serialize_str returns Value::String(value.to_owned()).
		value := Value.string(values[index].clone())
		assert_value_encoding(&value, &expected[index], &expected[index])
	}
}

fn test_source_write_bool() {
	values := [true, false]
	expected := ['true', 'false']
	for index in 0 .. values.len {
		value := Value.boolean(values[index])
		assert_value_encoding(&value, &expected[index], &expected[index])
	}
}

fn test_source_write_char() {
	// value::Serializer::serialize_char pushes the character into a String.
	values := [`n`, `"`, `\\`, `/`, `\b`, `\f`, `\n`, `\r`, `\t`, rune(0x0b), `Σ`]
	expected := ['"n"', '"\\\""', '"\\\\"', '"/"', '"\\b"', '"\\f"', '"\\n"', '"\\r"', '"\\t"',
		'"\\u000b"', '"Σ"']
	for index in 0 .. values.len {
		value := Value.string(values[index].str())
		assert_value_encoding(&value, &expected[index], &expected[index])
	}
}

// Original nested vectors use the same [1, 2, 3] payload in three positions.
fn encode_source_three_numbers() Value {
	return Value.array_value([
		Value.from_number(Number.from_i64(1)),
		Value.from_number(Number.from_i64(2)),
		Value.from_number(Number.from_i64(3)),
	])
}

fn test_source_write_list() {
	cases := encode_source_cases()
	values := [
		Value.array_value([]Value{}),
		Value.array_value([Value.boolean(true)]),
		Value.array_value([Value.boolean(true), Value.boolean(false)]),
		Value.array_value([
			Value.array_value([]Value{}),
			Value.array_value([]Value{}),
			Value.array_value([]Value{}),
		]),
		Value.array_value([
			encode_source_three_numbers(),
			Value.array_value([]Value{}),
			Value.array_value([]Value{}),
		]),
		Value.array_value([
			Value.array_value([]Value{}),
			encode_source_three_numbers(),
			Value.array_value([]Value{}),
		]),
		Value.array_value([
			Value.array_value([]Value{}),
			Value.array_value([]Value{}),
			encode_source_three_numbers(),
		]),
		Value.array_value([
			Value.boolean(false),
			Value{},
			Value.array_value([
				Value.string('foo\nbar'),
				Value.from_number(Number.from_f64(3.5) or { panic('finite number') }),
			]),
		]),
	]
	assert values.len == cases.lists.len
	for index in 0 .. values.len {
		assert_value_encoding(&values[index], &cases.lists[index].compact,
			&cases.lists[index].pretty)
	}
}

fn encode_source_empty_object() Value {
	return Value.object(map[string]Value{})
}

// Original test_write_object repeats this exact nested treemap payload.
fn encode_source_nested_object() Value {
	return Value.object({
		'a': Value.object({
			'a': encode_source_three_numbers()
		})
		'b': encode_source_empty_object()
		'c': encode_source_empty_object()
	})
}

fn test_source_write_object() {
	cases := encode_source_cases()
	values := [
		encode_source_empty_object(),
		Value.object({
			'a': Value.boolean(true)
		}),
		Value.object({
			'a': Value.boolean(true)
			'b': Value.boolean(false)
		}),
		Value.object({
			'a': encode_source_empty_object()
			'b': encode_source_empty_object()
			'c': encode_source_empty_object()
		}),
		Value.object({
			'a': encode_source_nested_object()
			'b': encode_source_empty_object()
			'c': encode_source_empty_object()
		}),
		Value.object({
			'a': encode_source_empty_object()
			'b': encode_source_nested_object()
			'c': encode_source_empty_object()
		}),
		Value.object({
			'a': encode_source_empty_object()
			'b': encode_source_empty_object()
			'c': encode_source_nested_object()
		}),
		// The source char key has become a String when it reaches Value::Object.
		Value.object({
			'c': Value{}
		}),
		Value.object({
			'b': Value.array_value([
				Value.object({
					'c': Value.string('\f\x1f\r')
				}),
				Value.object({
					'd': Value.string('')
				}),
			])
		}),
	]
	assert values.len == cases.objects.len
	for index in 0 .. values.len {
		assert_value_encoding(&values[index], &cases.objects[index].compact,
			&cases.objects[index].pretty)
	}
}

fn test_arbitrary_precision_encoder_emits_existing_number_text() {
	// NumberStrEmitter writes the arbitrary_precision payload without converting
	// it to an integer or float, even when the exponent is outside f64's range.
	for text in ['18446744073709551616', '-9223372036854775809', '1.2300e+99999'] {
		value := Value.from_number(Number.from_string_unchecked(text.clone()))
		assert_value_encoding(&value, &text, &text)
	}
}

fn test_encoder_borrows_keys_and_payloads_after_nested_empty_values() {
	mut key := 'z\nΣ'
	mut payload := 'value\t😀'
	$if ownership ? {
		key = key.to_owned()
		payload = payload.to_owned()
	}
	// Explicit runtime-owned key and payload allocations stay in the tree.
	// The insertion order differs from alphabetical order as with preserve_order.
	value := Value{
		kind:     .object
		keys:     [key, 'a']
		children: [
			Value.string(payload),
			Value.array_value([
				Value.object({
					'empty': Value.array_value([]Value{})
				}),
				Value.object(map[string]Value{}),
			]),
		]
	}
	compact := '{"z\\nΣ":"value\\t😀","a":[{"empty":[]},{}]}'
	pretty := '{\n  "z\\nΣ": "value\\t😀",\n  "a": [\n    {\n      "empty": []\n    },\n    {}\n  ]\n}'
	assert_value_encoding(&value, &compact, &pretty)
	assert_value_encoding(&value, &compact, &pretty)
	assert value.keys[0] == 'z\nΣ'
	assert value.children[0].text == 'value\t😀'
	assert value.children[1].children.len == 2
}
