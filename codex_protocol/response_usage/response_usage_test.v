module response_usage

import serde_json

// response_usage.rs has no source tests. These checks exercise its explicit V
// runtime derives against the pinned Serde/serde_json source behavior.
fn test_missing_fields_and_json_null_decode_to_none() {
	for encoded in ['{}', '{"amount":null}', '{"metadata":null}', '{"metadata":null,"amount":null}',
		'[null,null]'] {
		usage := ResponseUsageMetadata.deserialize_json(&encoded) or { panic(err) }
		assert usage == ResponseUsageMetadata{}
		assert usage.serialize_json() or { panic(err) } == '{"amount":null,"metadata":null}'
	}
}

fn test_response_fields_preserve_typed_json_and_empty_amounts() {
	for metadata in ['false', '1', '1.0', '"text"', '[]', '{"a":[null,true,2]}'] {
		encoded := '{"metadata":${metadata},"amount":""}'
		sequence := '["",${metadata}]'
		usage := ResponseUsageMetadata.deserialize_json(&encoded) or { panic(err) }
		from_sequence := ResponseUsageMetadata.deserialize_json(&sequence) or { panic(err) }
		assert usage == from_sequence
		assert usage.serialize_json() or { panic(err) } == '{"amount":"","metadata":${metadata}}'
		assert usage != ResponseUsageMetadata{}
	}
}

fn test_explicit_some_null_remains_distinct_from_none_in_eq_and_clone() {
	null_text := 'null'
	metadata := serde_json.from_str(&null_text) or { panic(err) }
	usage := ResponseUsageMetadata{ metadata: metadata }
	assert usage != ResponseUsageMetadata{}
	assert usage == usage.clone()
	encoded := usage.serialize_json() or { panic(err) }
	assert encoded == '{"amount":null,"metadata":null}'
	decoded := ResponseUsageMetadata.deserialize_json(&encoded) or { panic(err) }
	assert decoded == ResponseUsageMetadata{}
	assert decoded != usage
}

fn test_value_equality_keeps_number_kinds_and_compares_object_contents() {
	integer_text := '{"metadata":1}'
	float_text := '{"metadata":1.0}'
	positive_zero_text := '{"metadata":0.0}'
	negative_zero_text := '{"metadata":-0.0}'
	first_object_text := '{"metadata":{"a":1,"b":[false]}}'
	second_object_text := '{"metadata":{"b":[false],"a":1}}'
	integer := ResponseUsageMetadata.deserialize_json(&integer_text) or { panic(err) }
	float_value := ResponseUsageMetadata.deserialize_json(&float_text) or { panic(err) }
	positive_zero := ResponseUsageMetadata.deserialize_json(&positive_zero_text) or { panic(err) }
	negative_zero := ResponseUsageMetadata.deserialize_json(&negative_zero_text) or { panic(err) }
	first_object := ResponseUsageMetadata.deserialize_json(&first_object_text) or { panic(err) }
	second_object := ResponseUsageMetadata.deserialize_json(&second_object_text) or { panic(err) }
	assert integer != float_value
	assert positive_zero != negative_zero
	assert first_object == second_object
}

struct InvalidInput {
	encoded string
	message string
}

fn test_serde_errors_follow_field_order_and_reject_duplicates_and_short_sequences() {
	cases := [
		InvalidInput{'[]', 'invalid length 0, expected struct ResponseUsageMetadata with 2 elements'},
		InvalidInput{'[null]', 'invalid length 1, expected struct ResponseUsageMetadata with 2 elements'},
		InvalidInput{'[false]', 'invalid type: boolean `false`, expected a string'},
		InvalidInput{'[null,null,1e999]', 'trailing characters'},
		InvalidInput{'{"amount":null,"amount":1e999}', 'duplicate field `amount`'},
		InvalidInput{'{"metadata":null,"metadata":1e999}', 'duplicate field `metadata`'},
		InvalidInput{'{"amount":false,"metadata":1e999}', 'invalid type: boolean `false`, expected a string'},
		InvalidInput{'true', 'invalid type: boolean `true`, expected struct ResponseUsageMetadata'},
	]
	for index in 0 .. cases.len {
		item := &cases[index]
		if _ := ResponseUsageMetadata.deserialize_json(&item.encoded) {
			assert false, item.encoded
		} else {
			assert err.msg() == item.message
		}
	}
	for encoded in ['{"amount":{}}', '{"amount":[]}', '{"amount":1}', '{"amount":"\\ud800"}'] {
		if _ := ResponseUsageMetadata.deserialize_json(&encoded) {
			assert false, encoded
		}
	}
}

fn test_ignored_values_and_metadata_retained_values_have_source_depth_behavior() {
	ignored := '{"unknown":1e999,"also_ignored":{"x":"\\ud800"}}'
	assert ResponseUsageMetadata.deserialize_json(&ignored) or { panic(err) } == ResponseUsageMetadata{}
	deep_ignored := '{"unknown":${'['.repeat(200)}null${']'.repeat(200)}}'
	assert ResponseUsageMetadata.deserialize_json(&deep_ignored) or { panic(err) } == ResponseUsageMetadata{}
	for count in [126, 127] {
		metadata := '${'['.repeat(count)}null${']'.repeat(count)}'
		for encoded in ['{"metadata":${metadata}}', '[null,${metadata}]'] {
			if _ := ResponseUsageMetadata.deserialize_json(&encoded) {
				assert count == 126
			} else {
				assert count == 127
				assert err.msg().contains('recursion limit exceeded')
			}
		}
	}
}

fn test_arbitrary_precision_metadata_retains_original_digits() {
	text := '{"metadata":1e999}'
	usage := ResponseUsageMetadata.deserialize_json(&text) or { panic(err) }
	assert usage.serialize_json() or { panic(err) } == '{"amount":null,"metadata":1e+999}'
}
