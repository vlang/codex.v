module models

import serde_json

// These cases check the concrete serde derive mappings against the pinned
// serde 1.0.228 Content/identifier visitors and serde_json 1.0.149 JSON visitor.
fn test_function_output_preserves_nested_duplicate_enum_keys() {
	for source in [
		'{"type":"input_image","image_url":"x","detail":{"high":null,"high":null}}',
		'["input_image","x",{"high":null,"high":null}]',
	] {
		if _ := FunctionCallOutputContentItem.deserialize_json(&source) {
			assert false, 'the Rust unit-enum map requires exactly one entry'
		} else {
			assert err.msg().contains('single key')
		}
		body := '[' + source + ']'
		if _ := FunctionCallOutputBody.deserialize_json(&body) {
			assert false, 'buffered maps must retain duplicate keys'
		} else {
			assert err.msg().contains('untagged enum FunctionCallOutputBody')
		}
	}
}

fn test_function_output_buffered_identifier_indices_follow_serde() ! {
	for source in [
		'{"type":0,"text":"ok"}',
		'[0,"ok"]',
	] {
		if _ := FunctionCallOutputContentItem.deserialize_json(&source) {
			assert false, 'the direct JSON identifier visitor requires a string'
		} else {
			assert err.msg().len > 0
		}
		body_json := '[' + source + ']'
		body := FunctionCallOutputBody.deserialize_json(&body_json)!
		assert body.kind == .content_items
		assert body.content_items == [FunctionCallOutputContentItem{ kind: .input_text, text: 'ok' }]
	}
	for source in [
		'[{"type":1,"image_url":"image"}]',
		'[{"type":2,"audio_url":"audio"}]',
		'[{"type":3,"encrypted_content":"enc"}]',
	] {
		body := FunctionCallOutputBody.deserialize_json(&source)!
		assert body.content_items.len == 1
	}
	for source in [
		'[{"type":4,"text":"ok"}]',
		'[{"type":0.0,"text":"ok"}]',
		'[{"type":-0,"text":"ok"}]',
		'[{"type":-1,"text":"ok"}]',
		'[{"type":0e0,"text":"ok"}]',
		'[{"type":1e999,"text":"ok"}]',
		'[{"type":18446744073709551615,"text":"ok"}]',
		'[{"type":18446744073709551616,"text":"ok"}]',
		'[[-0,"ok"]]',
		'[[0.0,"ok"]]',
		'[[0e0,"ok"]]',
	] {
		if _ := FunctionCallOutputBody.deserialize_json(&source) {
			assert false
		} else {
			assert err.msg() == 'data did not match any variant of untagged enum FunctionCallOutputBody'
		}
	}
}

fn test_function_output_buffered_identifier_preserves_content_numeric_kind() ! {
	// The generated variant identifier visitor implements visit_u64. Content's
	// I64(0) from -0 must not be reinterpreted as that unsigned variant index.
	for source, expected in {
		'-0':                   'invalid type: integer `0`, expected variant identifier'
		'-1':                   'invalid type: integer `-1`, expected variant identifier'
		'0.0':                  'invalid type: map, expected variant identifier'
		'0e0':                  'invalid type: map, expected variant identifier'
		'1e999':                'invalid type: map, expected variant identifier'
		'18446744073709551616': 'invalid type: map, expected variant identifier'
		'4':                    'invalid value: integer `4`, expected variant index 0 <= i < 4'
	} {
		value := serde_json.raw_json_value(&source)!
		if _ := deserialize_function_output_kind(&value, .buffered_content) {
			assert false, source
		} else {
			assert err.msg() == expected, source
		}
	}
}

fn test_function_output_tagged_sequences_preserve_field_defaults() ! {
	for source in [
		'["input_image","image"]',
		'["input_image","image",null]',
	] {
		item := FunctionCallOutputContentItem.deserialize_json(&source)!
		assert item == FunctionCallOutputContentItem{ kind: .input_image, image_url: 'image', detail: none }
	}
	with_detail := '["input_image","image","high"]'
	item := FunctionCallOutputContentItem.deserialize_json(&with_detail)!
	assert item == FunctionCallOutputContentItem{ kind: .input_image, image_url: 'image', detail: ImageDetail.high }
	for invalid in ['["input_text"]', '["input_text","text",null]', '["input_image","image",null,null]'] {
		if _ := FunctionCallOutputContentItem.deserialize_json(&invalid) {
			assert false
		} else {
			assert err.msg().len > 0
		}
	}
}

fn test_function_output_content_buffering_preserves_numeric_error_precedence() {
	// With arbitrary_precision, 1e999 is valid buffered Content::Map. The tag
	// visitor's unknown-variant error wins in either field order.
	for source in [
		'{"type":"bogus","x":1e999}',
		'{"x":1e999,"type":"bogus"}',
	] {
		if _ := FunctionCallOutputContentItem.deserialize_json(&source) {
			assert false
		} else {
			assert err.msg().contains('unknown variant `bogus`')
		}
		buffered := '[' + source + ']'
		if _ := FunctionCallOutputBody.deserialize_json(&buffered) {
			assert false
		} else {
			assert err.msg() == 'data did not match any variant of untagged enum FunctionCallOutputBody'
		}
	}
	invalid_payload := '{"type":"input_text","text":0,"x":1e999}'
	if _ := FunctionCallOutputContentItem.deserialize_json(&invalid_payload) {
		assert false
	} else {
		assert err.msg() == 'invalid type: integer `0`, expected a string'
	}
}

fn test_function_output_content_buffering_retains_arbitrary_precision_maps() ! {
	for source in [
		'{"type":"input_text","text":"ok","x":1e999}',
		'{"x":1e999,"type":"input_text","text":"ok"}',
		'{"x":{"$serde_json::private::Number":"not a number"},"type":"input_text","text":"ok"}',
		'{"x":{"$serde_json::private::RawValue":"not JSON"},"type":"input_text","text":"ok"}',
	] {
		item := FunctionCallOutputContentItem.deserialize_json(&source)!
		assert item == FunctionCallOutputContentItem{ kind: .input_text, text: 'ok' }
		buffered := '[' + source + ']'
		body := FunctionCallOutputBody.deserialize_json(&buffered)!
		assert body.kind == .content_items
		assert body.content_items == [FunctionCallOutputContentItem{ kind: .input_text, text: 'ok' }]
	}
}

fn test_function_output_string_payload_uses_buffered_numeric_type() {
	for number, expected in {
		'-0':                   'invalid type: integer `0`, expected a string'
		'0.0':                  'invalid type: map, expected a string'
		'1e999':                'invalid type: map, expected a string'
		'18446744073709551616': 'invalid type: map, expected a string'
		'-9223372036854775809': 'invalid type: map, expected a string'
	} {
		for source in [
			'{"type":"input_text","text":${number}}',
			'["input_text",${number}]',
		] {
			if _ := FunctionCallOutputContentItem.deserialize_json(&source) {
				assert false, source
			} else {
				assert err.msg() == expected, source
			}
		}
	}
}

fn test_function_output_content_retains_the_parent_recursion_depth() ! {
	allowed := '{"type":"input_text","text":"ok","ignored":' + '['.repeat(126) + 'null' + ']'.repeat(126) + '}'
	item := FunctionCallOutputContentItem.deserialize_json(&allowed)!
	assert item == FunctionCallOutputContentItem{ kind: .input_text, text: 'ok' }
	too_deep := '{"type":"input_text","text":"ok","ignored":' + '['.repeat(127) + 'null' + ']'.repeat(127) + '}'
	if _ := FunctionCallOutputContentItem.deserialize_json(&too_deep) {
		assert false
	} else {
		assert err.msg().contains('recursion limit')
	}
}
