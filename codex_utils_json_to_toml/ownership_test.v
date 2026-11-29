module codex_utils_json_to_toml

import math
import serde_json
import toml

fn json_to_toml_owned_fixture(value string) string {
	$if ownership ? {
		return value.to_owned()
	} $else {
		return value.clone()
	}
}

fn test_owned_string_moves_into_toml_without_reallocating() {
	text := json_to_toml_owned_fixture('owned λ string')
	allocation := voidptr(text.str)
	converted := json_to_toml(serde_json.Value.string(text))
	if converted is string {
		assert converted == 'owned λ string'
		assert voidptr(converted.str) == allocation
	} else {
		assert false, 'JSON String must remain a TOML String'
	}
}

fn test_consuming_array_preserves_order_and_string_allocations() {
	first := json_to_toml_owned_fixture('first')
	last := json_to_toml_owned_fixture('last')
	first_allocation := voidptr(first.str)
	last_allocation := voidptr(last.str)
	converted := json_to_toml(serde_json.Value.array_value([
		serde_json.Value.string(first),
		serde_json.Value.boolean(true),
		serde_json.Value.array_value([
			serde_json.Value.from_number(serde_json.Number.from_i64(9)),
			serde_json.Value{},
		]),
		serde_json.Value.string(last),
	]))
	assert converted == toml.Any([
		toml.Any('first'),
		toml.Any(true),
		toml.Any([toml.Any(i64(9)), toml.Any('')]),
		toml.Any('last'),
	])
	if converted is []toml.Any {
		assert_string_allocation(&converted[0], first_allocation)
		assert_string_allocation(&converted[3], last_allocation)
	} else {
		assert false, 'JSON Array must remain a TOML Array'
	}
}

fn assert_string_allocation(value &toml.Any, expected voidptr) {
	match value {
		string {
			assert voidptr(value.str) == expected
		}
		else {
			assert false, 'expected a string'
		}
	}
}

fn test_consuming_objects_keep_workspace_preserve_order() ! {
	source := json_to_toml_owned_fixture('{"z":"last letter","a":{"b":2,"a":1},"m":[true,null]}')
	converted := json_to_toml(serde_json.from_str(&source)!)
	if converted is map[string]toml.Any {
		assert converted.keys() == ['z', 'a', 'm']
		for key, nested in converted {
			if key == 'a' {
				if nested is map[string]toml.Any {
					assert nested.keys() == ['b', 'a']
				} else {
					assert false, 'nested JSON Object must remain a TOML Table'
				}
			}
		}
	} else {
		assert false, 'JSON Object must remain a TOML Table'
	}
	// The parser borrows its input even though the converter consumes the Value.
	again := json_to_toml(serde_json.from_str(&source)!)
	assert toml.Any(converted) == again
	assert source == '{"z":"last letter","a":{"b":2,"a":1},"m":[true,null]}'
}

fn test_number_variants_and_signed_integer_boundaries() {
	assert json_to_toml(serde_json.Value.from_number(serde_json.Number.from_i64(i64(-9223372036854775807) - 1))) == toml.Any(i64(-9223372036854775807) - 1)
	assert json_to_toml(serde_json.Value.from_number(serde_json.Number.from_i64(9223372036854775807))) == toml.Any(i64(9223372036854775807))
	assert json_to_toml(serde_json.Value.from_number(serde_json.Number.from_u64(u64(9223372036854775808)))) == toml.Any(math.f64_from_bits(0x43e0000000000000))
	assert json_to_toml(serde_json.Value.from_number(serde_json.Number.from_u64(u64(18446744073709551615)))) == toml.Any(math.f64_from_bits(0x43f0000000000000))
	assert json_to_toml(serde_json.Value.from_number(serde_json.Number.from_f64(1.0) or { panic('finite JSON float') })) == toml.Any(f64(1.0))
	negative_zero := json_to_toml(serde_json.Value.from_number(serde_json.Number.from_f64(math.f64_from_bits(0x8000000000000000)) or { panic('finite JSON float') }))
	if negative_zero is f64 {
		assert math.f64_bits(negative_zero) == u64(0x8000000000000000)
	} else {
		assert false, 'floating negative zero must remain a float'
	}
}

fn test_arbitrary_precision_number_string_fallback_and_underflow() {
	// serde_json 1.0.149 tests/test.rs uses this hidden source constructor for
	// arbitrary_precision values. Its test_value_as_f64 requires None for 1e1000.
	too_large := serde_json.Number.from_string_unchecked(json_to_toml_owned_fixture('1e+1000'))
	assert json_to_toml(serde_json.Value.from_number(too_large)) == toml.Any('1e+1000')
	too_small := serde_json.Number.from_string_unchecked(json_to_toml_owned_fixture('-1e+1000'))
	assert json_to_toml(serde_json.Value.from_number(too_small)) == toml.Any('-1e+1000')
	underflow := json_to_toml(serde_json.Value.from_number(serde_json.Number.from_string_unchecked(json_to_toml_owned_fixture('-1e-999'))))
	if underflow is f64 {
		assert math.f64_bits(underflow) == u64(0x8000000000000000)
	} else {
		assert false, 'finite underflow must remain a floating signed zero'
	}
	assert json_to_toml(serde_json.Value.from_number(serde_json.Number.from_string_unchecked(json_to_toml_owned_fixture('5e-324')))) == toml.Any(math.f64_from_bits(1))
}

fn test_number_parse_uses_all_digits_and_borrows_its_owner() {
	// Exactly halfway between 1 and the next f64, then just above the halfway
	// value. Keeping only 18 significant digits loses this distinction.
	halfway := serde_json.Number.from_string_unchecked(json_to_toml_owned_fixture('1.00000000000000011102230246251565404236316680908203125'))
	above := serde_json.Number.from_string_unchecked(json_to_toml_owned_fixture('1.00000000000000011102230246251565404236316680908203126'))
	assert math.f64_bits(halfway.as_f64() or { panic('finite decimal') }) == u64(0x3ff0000000000000)
	assert math.f64_bits(above.as_f64() or { panic('finite decimal') }) == u64(0x3ff0000000000001)
	assert math.f64_bits(above.as_f64() or { panic('finite decimal') }) == u64(0x3ff0000000000001)
	assert above.as_i64() == none
	assert above.to_string() == '1.00000000000000011102230246251565404236316680908203126'
	assert json_to_toml(serde_json.Value.from_number(above)) == toml.Any(math.f64_from_bits(0x3ff0000000000001))
}

fn test_number_parse_rejects_unconsumed_bytes_and_nonfinite_values() {
	for text in ['', '1.25tail', '1.25\x00tail', '1e+1000', 'NaN', 'inf', '-inf'] {
		number := serde_json.Number.from_string_unchecked(json_to_toml_owned_fixture(text.clone()))
		assert number.as_f64() == none
		assert number.to_string() == text
	}
	assert serde_json.Number.from_f64(math.inf(1)) == none
	assert serde_json.Number.from_f64(math.inf(-1)) == none
	assert serde_json.Number.from_f64(math.nan()) == none
}
