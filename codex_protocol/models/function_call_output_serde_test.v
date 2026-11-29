module models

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
	] {
		if _ := FunctionCallOutputBody.deserialize_json(&source) {
			assert false
		} else {
			assert err.msg().len > 0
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
	unknown_first := '{"type":"bogus","x":1e999}'
	if _ := FunctionCallOutputContentItem.deserialize_json(&unknown_first) {
		assert false
	} else {
		assert err.msg().contains('unknown variant')
	}
	for source in [
		'{"x":1e999,"type":"bogus"}',
		'{"type":"input_text","text":0,"x":1e999}',
	] {
		if _ := FunctionCallOutputContentItem.deserialize_json(&source) {
			assert false
		} else {
			assert !err.msg().contains('unknown variant')
			assert !err.msg().contains('expected a string')
		}
	}
	buffered := '[' + unknown_first + ']'
	if _ := FunctionCallOutputBody.deserialize_json(&buffered) {
		assert false
	} else {
		assert !err.msg().contains('unknown variant')
		assert !err.msg().contains('untagged enum')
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
