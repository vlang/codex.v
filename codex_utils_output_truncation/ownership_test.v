module codex_utils_output_truncation

import codex_protocol.models

fn output_owned_string(value &string) string {
	$if ownership ? {
		return value.to_owned()
	} $else {
		return value.clone()
	}
}

fn test_borrowed_output_inputs_remain_reusable() {
	text_literal := 'abcdefgh\nijklmnop'
	text := output_owned_string(&text_literal)
	for _ in 0 .. 2 {
		assert truncate_text(&text, TruncationPolicy{ kind: .bytes, limit: 8 }) == 'abcd…9 chars truncated…mnop'
		assert formatted_truncate_text(&text, TruncationPolicy{ kind: .tokens, limit: 2 }) == 'Warning: truncated output (original token count: 5)\nTotal output lines: 2\n\nabcd…3 tokens truncated…mnop'
		assert approx_token_count(&text) == 5
	}
	assert text == text_literal

	image_literal := 'img:one'
	audio_literal := 'audio:one'
	encrypted_literal := 'enc_opaque'
	items := [
		models.FunctionCallOutputContentItem{
			kind: .input_text
			text: output_owned_string(&text_literal)
		},
		models.FunctionCallOutputContentItem{
			kind:      .input_image
			image_url: output_owned_string(&image_literal)
			detail:    models.default_image_detail
		},
		models.FunctionCallOutputContentItem{
			kind:      .input_audio
			audio_url: output_owned_string(&audio_literal)
		},
		models.FunctionCallOutputContentItem{
			kind:              .encrypted_content
			encrypted_content: output_owned_string(&encrypted_literal)
		},
	]
	for _ in 0 .. 2 {
		copy, count := formatted_truncate_text_content_items_with_policy(&items,
			TruncationPolicy{ kind: .bytes, limit: 64 })
		assert copy == items
		assert count == none
		truncated := truncate_function_output_items_with_policy(&items,
			TruncationPolicy{ kind: .tokens, limit: 6 }, fn (_ &string) usize { return 1 })
		assert truncated == items
	}
	assert items[0].text == text_literal
	assert items[1].image_url == image_literal
	assert items[2].audio_url == audio_literal
	assert items[3].encrypted_content == encrypted_literal

	mut payload := models.FunctionCallOutputPayload.from_content_items(items.map(it.clone()))
	payload.success = false
	truncate_function_output_payload(mut payload, TruncationPolicy{ kind: .bytes, limit: 8 },
		fn (_ &string) usize { return 1 })
	assert payload.success or { panic('expected success metadata') } == false
	assert payload.body.kind == .content_items
	assert payload.body.content_items.len == 4
	assert payload.body.content_items[0].text == 'abcd…9 chars truncated…mnop'
	assert payload.body.content_items[1].image_url == image_literal
	assert payload.body.content_items[2].encrypted_content == encrypted_literal
	assert payload.body.content_items[3].text == '[omitted 1 audio items ...]'
	assert items[0].text == text_literal

	mut text_payload := models.FunctionCallOutputPayload.from_text(output_owned_string(&text_literal))
	text_payload.success = true
	truncate_function_output_payload(mut text_payload, TruncationPolicy{ kind: .bytes, limit: 8 },
		fn (_ &string) usize { return 0 })
	assert text_payload.success or { panic('expected success metadata') }
	assert text_payload.body.kind == .text
	assert text_payload.body.text == 'abcd…9 chars truncated…mnop'
}
