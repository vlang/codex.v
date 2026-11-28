module models

// These six tests translate their complete counterparts in protocol/src/models.rs.
fn test_function_call_output_content_items_to_text_joins_text_segments() {
	content_items := [
		FunctionCallOutputContentItem{ kind: .input_text, text: 'line 1' },
		FunctionCallOutputContentItem{ kind: .input_image, image_url: 'data:image/png;base64,AAA', detail: default_image_detail },
		FunctionCallOutputContentItem{ kind: .input_text, text: 'line 2' },
	]
	text := function_call_output_content_items_to_text(&content_items)
	assert (text or { panic('expected plaintext') }) == 'line 1\nline 2'
}

fn test_function_call_output_content_items_to_text_ignores_blank_text_and_media() {
	content_items := [
		FunctionCallOutputContentItem{ kind: .input_text, text: '   ' },
		FunctionCallOutputContentItem{ kind: .input_image, image_url: 'data:image/png;base64,AAA', detail: default_image_detail },
		FunctionCallOutputContentItem{ kind: .input_audio, audio_url: 'data:audio/wav;base64,AAA' },
		FunctionCallOutputContentItem{ kind: .encrypted_content, encrypted_content: 'enc_opaque' },
	]
	text := function_call_output_content_items_to_text(&content_items)
	assert text == none
}

fn test_function_call_output_body_to_text_returns_plain_text_content() {
	body := FunctionCallOutputBody{ kind: .text, text: 'ok' }
	text := body.to_text()
	assert (text or { panic('expected plaintext') }) == 'ok'
}

fn test_function_call_output_body_to_text_uses_content_item_fallback() {
	body := FunctionCallOutputBody{
		kind:          .content_items
		content_items: [
			FunctionCallOutputContentItem{ kind: .input_text, text: 'line 1' },
			FunctionCallOutputContentItem{ kind: .input_image, image_url: 'data:image/png;base64,AAA', detail: default_image_detail },
		]
	}
	text := body.to_text()
	assert (text or { panic('expected plaintext') }) == 'line 1'
}

fn test_deserializes_array_payload_into_items() ! {
	json := '[
        {"type": "input_text", "text": "note"},
        {"type": "input_image", "image_url": "data:image/png;base64,XYZ"}
    ]'
	payload := FunctionCallOutputPayload.deserialize_json(&json)!
	assert payload.success == none
	expected_items := [
		FunctionCallOutputContentItem{ kind: .input_text, text: 'note' },
		FunctionCallOutputContentItem{ kind: .input_image, image_url: 'data:image/png;base64,XYZ', detail: none },
	]
	assert payload.body == FunctionCallOutputBody{ kind: .content_items, content_items: expected_items.map(it.clone()) }
	// Exact serde_json::to_string(&expected_items) oracle from the source test.
	assert payload.serialize_json()! == '[{"type":"input_text","text":"note"},{"type":"input_image","image_url":"data:image/png;base64,XYZ"}]'
}

fn test_deserializes_encrypted_array_payload_into_items() ! {
	json := '[
        {"type": "encrypted_content", "encrypted_content": "enc_opaque"}
    ]'
	payload := FunctionCallOutputPayload.deserialize_json(&json)!
	expected_items := [FunctionCallOutputContentItem{ kind: .encrypted_content, encrypted_content: 'enc_opaque' }]
	assert payload.success == none
	assert payload.body == FunctionCallOutputBody{ kind: .content_items, content_items: expected_items.map(it.clone()) }
	assert payload.serialize_json()! == '[{"type":"encrypted_content","encrypted_content":"enc_opaque"}]'
}
