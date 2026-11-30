module serde_json

import math

// Source: serde_json 1.0.149 tests/test.rs::test_parse_i64,
// test_parse_u64, test_value_as_f64, and their test_parse_ok helper, at
// 4f6dbfac79647d032b0997b5ab73022340c6dab7. Codex enables arbitrary_precision.
struct SourceSignedNumberCase {
	input    string
	expected i64
}

struct SourceUnsignedNumberCase {
	input    string
	expected u64
}

fn assert_source_signed_number_case(pair &SourceSignedNumberCase) ! {
	assert deserialize_i64(&pair.input)! == pair.expected
	// The concrete typed visitor accepts &string in V. These source fixtures
	// are ASCII numbers, so bytestr supplies its original from_slice input.
	bytes := pair.input.bytes()
	from_bytes := from_slice(&bytes)!
	assert from_bytes.as_i64() or { panic('signed slice value') } == pair.expected
	slice_text := bytes.bytestr()
	assert deserialize_i64(&slice_text)! == pair.expected

	// Make sure we can deserialize into a `Value`.
	json_value := from_str(&pair.input)!
	expected_value := Value.from_number(Number.from_i64(pair.expected))
	assert json_value.equals(&expected_value)

	// Make sure we can deserialize from a `&Value`.
	assert json_value.as_i64() or { panic('borrowed signed value') } == pair.expected

	// Make sure we can deserialize from a `Value`.
	// The concrete consuming enum match replaces Rust's generic visitor call.
	variant := json_value.clone().into_variant()
	match variant {
		Number {
			assert variant.as_i64() or { panic('owned signed number') } == pair.expected
		}
		else {
			assert false, 'expected Number'
		}
	}

	// Make sure we can round trip back to `Value`.
	json_value2 := from_value_owned[Value](json_value.clone(), fn (value Value) !Value {
		return value
	})!
	assert json_value2.equals(&json_value)

	// Make sure we can fully ignore.
	assert_source_number_can_be_ignored(&pair.input)!
	// The source helper excludes numeric values from its prefix-EOF loop,
	// because a prefix of a number may be a valid number.
}

fn assert_source_unsigned_number_case(pair &SourceUnsignedNumberCase) ! {
	assert deserialize_u64(&pair.input)! == pair.expected
	// V's concrete visitor takes &string; the source numeric bytes are ASCII.
	bytes := pair.input.bytes()
	from_bytes := from_slice(&bytes)!
	assert from_bytes.as_u64() or { panic('unsigned slice value') } == pair.expected
	slice_text := bytes.bytestr()
	assert deserialize_u64(&slice_text)! == pair.expected

	// Make sure we can deserialize into a `Value`.
	json_value := from_str(&pair.input)!
	expected_value := Value.from_number(Number.from_u64(pair.expected))
	assert json_value.equals(&expected_value)

	// Make sure we can deserialize from a `&Value`.
	assert json_value.as_u64() or { panic('borrowed unsigned value') } == pair.expected

	// Make sure we can deserialize from a `Value`.
	// The concrete consuming enum match replaces Rust's generic visitor call.
	variant := json_value.clone().into_variant()
	match variant {
		Number {
			assert variant.as_u64() or { panic('owned unsigned number') } == pair.expected
		}
		else {
			assert false, 'expected Number'
		}
	}

	// Make sure we can round trip back to `Value`.
	json_value2 := from_value_owned[Value](json_value.clone(), fn (value Value) !Value {
		return value
	})!
	assert json_value2.equals(&json_value)

	// Make sure we can fully ignore.
	assert_source_number_can_be_ignored(&pair.input)!
	// Numeric prefixes are intentionally excluded by the source helper.
}

fn assert_source_number_can_be_ignored(input &string) ! {
	twoline := *input + '\n3735928559'
	mut parser := Parser{ text: &twoline }
	parser.ignore_value()!
	expected := 'u64'
	number := parser.parse_typed_number(&expected)!
	assert number.kind == .unsigned
	assert number.unsigned_value == u64(0xDEAD_BEEF)
}

fn test_source_parse_i64() ! {
	minimum := i64(-9223372036854775807) - 1
	maximum := i64(9223372036854775807)
	cases := [
		SourceSignedNumberCase{ input: '-2', expected: -2 },
		SourceSignedNumberCase{ input: '-1234', expected: -1234 },
		SourceSignedNumberCase{ input: ' -1234 ', expected: -1234 },
		SourceSignedNumberCase{ input: minimum.str(), expected: minimum },
		SourceSignedNumberCase{ input: maximum.str(), expected: maximum },
	]
	for index in 0 .. cases.len {
		assert_source_signed_number_case(&cases[index])!
	}
}

fn test_source_parse_u64() ! {
	maximum := ~u64(0)
	cases := [
		SourceUnsignedNumberCase{ input: '0', expected: 0 },
		SourceUnsignedNumberCase{ input: '3', expected: 3 },
		SourceUnsignedNumberCase{ input: '1234', expected: 1234 },
		SourceUnsignedNumberCase{ input: maximum.str(), expected: maximum },
	]
	for index in 0 .. cases.len {
		assert_source_unsigned_number_case(&cases[index])!
	}
}

fn test_source_value_as_f64() ! {
	text := '1e1000'
	value := from_str(&text)!
	// The source arbitrary_precision branch preserves the number, then returns
	// None when its decimal string cannot be represented by a finite f64.
	assert value.as_f64() == none
}

// Mapping tests below exercise the selected source parse_integer/parse_number,
// parse_any_number, NumberDeserializer, and Number accessor branches.
fn assert_typed_integer_rejects_float(input &string) {
	if _ := deserialize_i64(input) {
		assert false, 'i64 accepted ${*input}'
	} else {
		assert err.msg().starts_with('invalid type: floating point `'), '${*input}: ${err.msg()}'
		assert err.msg().ends_with(', expected i64 at line 1 column ${input.len}'), '${*input}: ${err.msg()}'
	}
	if _ := deserialize_u64(input) {
		assert false, 'u64 accepted ${*input}'
	} else {
		assert err.msg().starts_with('invalid type: floating point `'), '${*input}: ${err.msg()}'
		assert err.msg().ends_with(', expected u64 at line 1 column ${input.len}'), '${*input}: ${err.msg()}'
	}
}

fn test_typed_integer_visitors_reject_negative_zero_decimal_and_exponent() {
	for input in ['-0', '-0.0', '-0e2', '-0.0e2', '0.0', '1.0', '1e0', '1E+0', '1.25e2', '1e-999',
		'-1e-999', '0e2147483648', '-0e2147483648',
		'1e-4000000000000000000000000000000000000000000000000'] {
		assert_typed_integer_rejects_float(&input)
	}
	negative_zero := '-0'
	if _ := deserialize_u64(&negative_zero) {
		assert false
	} else {
		assert err.msg() == 'invalid type: floating point `-0.0`, expected u64 at line 1 column 2'
	}
}

fn test_typed_integer_visitors_preserve_bounds_and_overflow_kind() ! {
	zero := '0'
	signed_min := '-9223372036854775808'
	signed_max := '9223372036854775807'
	unsigned_max := '18446744073709551615'
	assert deserialize_i64(&zero)! == 0
	assert deserialize_u64(&zero)! == 0
	assert deserialize_i64(&signed_min)! == i64(-9223372036854775807) - 1
	assert deserialize_i64(&signed_max)! == i64(9223372036854775807)
	assert deserialize_u64(&unsigned_max)! == ~u64(0)
	for input in ['9223372036854775808', unsigned_max] {
		if _ := deserialize_i64(&input) {
			assert false, input
		} else {
			assert err.msg() == 'invalid value: integer `${input}`, expected i64 at line 1 column ${input.len}'
		}
	}
	for input in ['-1', signed_min] {
		if _ := deserialize_u64(&input) {
			assert false, input
		} else {
			assert err.msg() == 'invalid value: integer `${input}`, expected u64 at line 1 column ${input.len}'
		}
	}
	for input in ['18446744073709551616', '-9223372036854775809', '-18446744073709551616'] {
		assert_typed_integer_rejects_float(&input)
	}
}

fn test_typed_number_nonfinite_overflow_remains_valid_arbitrary_precision_value() ! {
	large_integer := '1' + '0'.repeat(400)
	for input in ['1e400', '-1e400', '1e999', '-1e999', '1e2147483648', '-1e2147483648', large_integer] {
		if _ := deserialize_i64(&input) {
			assert false, input
		} else {
			assert err.msg().starts_with('number out of range at line 1 column '), err.msg()
		}
		if _ := deserialize_u64(&input) {
			assert false, input
		} else {
			assert err.msg().starts_with('number out of range at line 1 column '), err.msg()
		}
		value := from_str(&input)!
		assert value.is_number()
		assert value.as_f64() == none
		assert !value.is_f64()
	}
	assert Number.from_f64(math.inf(1)) == none
	assert Number.from_f64(math.inf(-1)) == none
	assert Number.from_f64(math.nan()) == none
}

fn test_content_number_preserves_signed_zero_and_integer_visitor_kind() ! {
	for input, expected in {
		'-0':                   i64(0)
		'-1':                   i64(-1)
		'-9223372036854775808': i64(-9223372036854775807) - 1
	} {
		number := deserialize_content_number(&input)!
		assert number.kind == .signed, input
		assert number.signed_value == expected, input
	}
	for input, expected in {
		'0':                    u64(0)
		'9223372036854775808':  u64(9223372036854775808)
		'18446744073709551615': ~u64(0)
	} {
		number := deserialize_content_number(&input)!
		assert number.kind == .unsigned, input
		assert number.unsigned_value == expected, input
	}
	for input in ['null', 'true', 'false', '"1"', '[]', '{}'] {
		assert deserialize_content_number(&input)!.kind == .not_number, input
	}
}

fn test_content_decimal_and_large_integer_use_private_number_map() ! {
	for input, normalized in {
		'-0.0':                 '-0.0'
		'1.0':                  '1.0'
		'1e0':                  '1e+0'
		'1E+02':                '1e+02'
		'18446744073709551616': '18446744073709551616'
		'-9223372036854775809': '-9223372036854775809'
		'1e999':                '1e+999'
	} {
		number := deserialize_content_number(&input)!
		assert number.kind == .map, input
		content := deserialize_content_at_depth(&input, 0)!
		object := content.as_object()
		assert object.has_value
		assert object.len() == 1
		assert *object.key(0) == '$serde_json::private::Number'
		payload := object.get(&number_token)
		assert payload.has_value
		text := payload.value.as_str()
		assert text.has_value
		assert *text.value == normalized
		assert content.is_object()
	}
}

struct NumberAccessorCase {
	input    string
	signed   bool
	unsigned bool
	floating bool
	finite   bool
	value    f64
}

fn test_number_and_value_accessors_follow_arbitrary_precision_string() ! {
	cases := [
		NumberAccessorCase{ input: '0', signed: true, unsigned: true, finite: true },
		NumberAccessorCase{ input: '-1', signed: true, finite: true, value: -1 },
		NumberAccessorCase{ input: '9223372036854775807', signed: true, unsigned: true, finite: true, value: f64(9223372036854775807) },
		NumberAccessorCase{ input: '-9223372036854775808', signed: true, finite: true, value: f64(-9223372036854775807) - 1 },
		NumberAccessorCase{ input: '18446744073709551615', unsigned: true, finite: true, value: f64(~u64(0)) },
		NumberAccessorCase{ input: '18446744073709551616', finite: true, value: 18446744073709551616.0 },
		NumberAccessorCase{ input: '1.0', floating: true, finite: true, value: 1 },
		NumberAccessorCase{ input: '1e2', floating: true, finite: true, value: 100 },
		NumberAccessorCase{ input: '-1e-400', floating: true, finite: true },
		NumberAccessorCase{ input: '1e1000' },
	]
	for index in 0 .. cases.len {
		pair := &cases[index]
		number := Number.from_str(&pair.input)!
		value := from_str(&pair.input)!
		assert number.is_i64() == pair.signed, pair.input
		assert number.is_u64() == pair.unsigned, pair.input
		assert number.is_f64() == pair.floating, pair.input
		assert value.is_i64() == pair.signed, pair.input
		assert value.is_u64() == pair.unsigned, pair.input
		assert value.is_f64() == pair.floating, pair.input
		if pair.finite {
			assert number.as_f64() or { panic(pair.input) } == pair.value, pair.input
			assert value.as_f64() or { panic(pair.input) } == pair.value, pair.input
		} else {
			assert number.as_f64() == none
			assert value.as_f64() == none
		}
	}
	underflow := '-1e-400'
	number := Number.from_str(&underflow)!
	underflow_value := from_str(&underflow)!
	assert math.signbit(number.as_f64() or { panic('finite negative zero') })
	assert math.signbit(underflow_value.as_f64() or { panic('finite negative zero') })
	for input in ['null', 'false', '"1.0"', '[]', '{}'] {
		value := from_str(&input)!
		assert !value.is_number()
		assert !value.is_i64()
		assert !value.is_u64()
		assert !value.is_f64()
		assert value.as_f64() == none
	}
}
