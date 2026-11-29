module models

import codex_protocol.dynamic_tools

fn output_test_owned(value &string) string {
	$if ownership ? {
		return value.to_owned()
	} $else {
		return value.clone()
	}
}

fn test_output_views_borrow_the_original_payload() ! {
	literal := 'unchanged text'
	mut text_payload := FunctionCallOutputPayload.from_text(output_test_owned(&literal))
	text_payload.success = false
	for _ in 0 .. 2 {
		view := text_payload.text_content()
		assert view.has_value
		assert *view.value == literal
		assert !text_payload.content_items().has_value
		assert text_payload.serialize_json()! == '"unchanged text"'
		assert text_payload.str() == literal
		assert (text_payload.body.to_text() or { panic('expected text') }) == literal
	}
	assert text_payload.body.text == literal
	assert (text_payload.success or { panic('expected success flag') }) == false
	assert !text_payload.content_items_mut().has_value

	mut payload := FunctionCallOutputPayload.from_content_items([
		FunctionCallOutputContentItem{ kind: .input_text, text: output_test_owned(&literal) },
	])
	for _ in 0 .. 2 {
		view := payload.content_items()
		assert view.has_value
		assert view.body.content_items[0].text == literal
		assert !payload.text_content().has_value
		assert (payload.body.to_text() or { panic('expected text') }) == literal
		copy := payload.clone()
		assert copy.body.content_items[0].text == literal
	}
	mut mutable_view := payload.content_items_mut()
	assert mutable_view.has_value
	mutable_view.body.content_items << FunctionCallOutputContentItem{ kind: .input_text, text: output_test_owned(&literal) }
	assert payload.body.content_items.len == 2
	assert payload.body.content_items[0].text == literal
	assert payload.body.content_items[1].text == literal
}

fn test_output_serde_attributes_and_unicode_borrowing() ! {
	blank := '\u00a0\u2003\u0085'
	blank_items := [FunctionCallOutputContentItem{ kind: .input_text, text: output_test_owned(&blank) }]
	assert function_call_output_content_items_to_text(&blank_items) == none
	assert blank_items[0].text == blank
	for kind in [ImageDetail.auto, .low, .high, .original] {
		encoded := kind.serialize_json()!
		assert ImageDetail.deserialize_json(&encoded)! == kind
	}
	for encoded in [
		'{"type":"input_text","text":"hello"}',
		'{"type":"input_image","image_url":"img","detail":"original"}',
		'{"type":"input_audio","audio_url":"audio"}',
		'{"type":"encrypted_content","encrypted_content":"enc"}',
	] {
		item := FunctionCallOutputContentItem.deserialize_json(&encoded)!
		assert item.serialize_json()! == encoded
		assert item.clone().serialize_json()! == encoded
	}
	for invalid in [
		'{"type":"input_text"}',
		'{"type":"input_text","text":"one","text":"two"}',
		'{"type":"input_image","image_url":"img","detail":null,"detail":null}',
		'{"type":"input_audio","audio_url":null}',
	] {
		if _ := FunctionCallOutputContentItem.deserialize_json(&invalid) {
			assert false
		} else {
			assert err.msg().len > 0
		}
	}
	for source in [
		'{"type":"inputText","text":"hello"}',
		'{"type":"inputImage","imageUrl":"img"}',
		'{"type":"inputAudio","audioUrl":"audio"}',
	] {
		dynamic := dynamic_tools.DynamicToolCallOutputContentItem.deserialize_json(&source)!
		assert dynamic.serialize_json()! == source
		converted := FunctionCallOutputContentItem.from_dynamic(dynamic.clone())
		match dynamic.kind {
			.input_text {
				assert converted.kind == .input_text && converted.text == dynamic.text
			}
			.input_image {
				assert converted.kind == .input_image && converted.image_url == dynamic.image_url
				assert (converted.detail or { panic('expected detail') }) == default_image_detail
			}
			.input_audio {
				assert converted.kind == .input_audio && converted.audio_url == dynamic.audio_url
			}
		}
		assert dynamic.serialize_json()! == source
	}
}
