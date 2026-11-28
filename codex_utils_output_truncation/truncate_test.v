module codex_utils_output_truncation

import codex_protocol.models

fn test_truncate_bytes_less_than_placeholder_returns_placeholder() {
	content := 'example output'
	assert formatted_truncate_text(&content, TruncationPolicy{ kind: .bytes, limit: 1 }) == 'Warning: truncated output (original token count: 4)\nTotal output lines: 1\n\n…13 chars truncated…t'
}

fn test_truncate_tokens_less_than_placeholder_returns_placeholder() {
	content := 'example output'
	assert formatted_truncate_text(&content, TruncationPolicy{ kind: .tokens, limit: 1 }) == 'Warning: truncated output (original token count: 4)\nTotal output lines: 1\n\nex…3 tokens truncated…ut'
}

fn test_truncate_tokens_under_limit_returns_original() {
	content := 'example output'
	assert formatted_truncate_text(&content, TruncationPolicy{ kind: .tokens, limit: 10 }) == content
}

fn test_truncate_bytes_under_limit_returns_original() {
	content := 'example output'
	assert formatted_truncate_text(&content, TruncationPolicy{ kind: .bytes, limit: 20 }) == content
}

fn test_truncate_tokens_over_limit_returns_truncated() {
	content := 'this is an example of a long output that should be truncated'
	assert formatted_truncate_text(&content, TruncationPolicy{ kind: .tokens, limit: 5 }) == 'Warning: truncated output (original token count: 15)\nTotal output lines: 1\n\nthis is an…10 tokens truncated… truncated'
}

fn test_truncate_bytes_over_limit_returns_truncated() {
	content := 'this is an example of a long output that should be truncated'
	assert formatted_truncate_text(&content, TruncationPolicy{ kind: .bytes, limit: 30 }) == 'Warning: truncated output (original token count: 15)\nTotal output lines: 1\n\nthis is an exam…30 chars truncated…ld be truncated'
}

fn test_truncate_bytes_reports_original_line_count_when_truncated() {
	content := 'this is an example of a long output that should be truncated\nalso some other line'
	assert formatted_truncate_text(&content, TruncationPolicy{ kind: .bytes, limit: 30 }) == 'Warning: truncated output (original token count: 21)\nTotal output lines: 2\n\nthis is an exam…51 chars truncated…some other line'
}

fn test_truncate_tokens_reports_original_line_count_when_truncated() {
	content := 'this is an example of a long output that should be truncated\nalso some other line'
	assert formatted_truncate_text(&content, TruncationPolicy{ kind: .tokens, limit: 10 }) == 'Warning: truncated output (original token count: 21)\nTotal output lines: 2\n\nthis is an example o…11 tokens truncated…also some other line'
}

fn test_truncate_middle_bytes_handles_utf8_content() {
	s := '😀😀😀😀😀😀😀😀😀😀\nsecond line with text\n'
	out := truncate_text(&s, TruncationPolicy{ kind: .bytes, limit: 20 })
	assert out == '😀😀…21 chars truncated…with text\n'
}

fn test_truncates_across_multiple_under_limit_texts_and_reports_omitted() {
	chunk := 'alpha beta gamma delta epsilon zeta eta theta iota kappa lambda mu nu xi omicron pi rho sigma tau upsilon phi chi psi omega.\n'
	chunk_tokens := approx_token_count(&chunk)
	assert chunk_tokens > 0, 'chunk must consume tokens'
	limit := chunk_tokens * 3
	t1 := chunk.clone()
	t2 := chunk.clone()
	t3 := chunk.repeat(10)
	t4 := chunk.clone()
	t5 := chunk.clone()

	items := [
		models.FunctionCallOutputContentItem{ kind: .input_text, text: t1.clone() },
		models.FunctionCallOutputContentItem{ kind: .input_text, text: t2.clone() },
		models.FunctionCallOutputContentItem{
			kind:      .input_image
			image_url: 'img:mid'.clone()
			detail:    models.default_image_detail
		},
		models.FunctionCallOutputContentItem{ kind: .input_text, text: t3 },
		models.FunctionCallOutputContentItem{ kind: .input_text, text: t4 },
		models.FunctionCallOutputContentItem{ kind: .input_text, text: t5 },
	]

	output := truncate_function_output_items_with_policy(&items,
		TruncationPolicy{ kind: .tokens, limit: limit }, fn (_ &string) usize { return 0 })
	assert output.len == 5

	assert output[0].kind == .input_text, 'unexpected first item'
	first_text := &output[0].text
	assert *first_text == t1

	assert output[1].kind == .input_text, 'unexpected second item'
	second_text := &output[1].text
	assert *second_text == t2

	assert output[2] == models.FunctionCallOutputContentItem{
		kind:      .input_image
		image_url: 'img:mid'.clone()
		detail:    models.default_image_detail
	}

	assert output[3].kind == .input_text, 'unexpected fourth item'
	fourth_text := &output[3].text
	assert fourth_text.contains('tokens truncated'), 'expected marker in truncated snippet: ${*fourth_text}'

	assert output[4].kind == .input_text, 'unexpected summary item'
	summary_text := &output[4].text
	assert summary_text.contains('omitted 2 text items')
}

fn test_truncate_function_output_items_with_policy_discards_empty_text() {
	mut items := []models.FunctionCallOutputContentItem{len: 16_384, init: models.FunctionCallOutputContentItem{ kind: .input_text }}
	for policy in [TruncationPolicy{ kind: .bytes, limit: 0 },
		TruncationPolicy{ kind: .tokens, limit: 1 }] {
		assert truncate_function_output_items_with_policy(&items, policy, fn (_ &string) usize {
			return 0
		}) == []models.FunctionCallOutputContentItem{}
	}

	content := [
		models.FunctionCallOutputContentItem{ kind: .input_text, text: 'caption'.clone() },
		models.FunctionCallOutputContentItem{
			kind:      .input_image
			image_url: 'img:one'.clone()
			detail:    models.default_image_detail
		},
		models.FunctionCallOutputContentItem{ kind: .input_audio, audio_url: 'audio:one'.clone() },
		models.FunctionCallOutputContentItem{ kind: .encrypted_content, encrypted_content: 'enc_opaque'.clone() },
	]
	items << content.map(it.clone())
	for policy in [TruncationPolicy{ kind: .bytes, limit: 16 },
		TruncationPolicy{ kind: .tokens, limit: 4 }] {
		assert truncate_function_output_items_with_policy(&items, policy, fn (_ &string) usize {
			return 1
		}) == content
	}
}

fn test_formatted_truncate_text_content_items_with_policy_returns_original_under_limit() {
	items := [
		models.FunctionCallOutputContentItem{ kind: .input_text, text: 'alpha'.clone() },
		models.FunctionCallOutputContentItem{ kind: .input_text },
		models.FunctionCallOutputContentItem{ kind: .input_text, text: 'beta'.clone() },
	]

	output, original_token_count := formatted_truncate_text_content_items_with_policy(&items,
		TruncationPolicy{ kind: .bytes, limit: 32 })
	assert output == items
	assert original_token_count == none
}

fn test_formatted_truncate_text_content_items_with_policy_preserves_empty_leading_text_behavior() {
	items := [
		models.FunctionCallOutputContentItem{ kind: .input_text },
		models.FunctionCallOutputContentItem{ kind: .input_text, text: 'abc'.clone() },
	]

	output, original_token_count := formatted_truncate_text_content_items_with_policy(&items,
		TruncationPolicy{ kind: .bytes, limit: 0 })
	assert output == [models.FunctionCallOutputContentItem{
		kind: .input_text
		text: 'Warning: truncated output (original token count: 1)\nTotal output lines: 1\n\n…3 chars truncated…'.clone()
	}]
	assert original_token_count or { panic('expected original token count') } == 1
}

fn test_formatted_truncate_text_content_items_with_policy_merges_text_and_appends_media() {
	items := [
		models.FunctionCallOutputContentItem{ kind: .input_text, text: 'abcd'.clone() },
		models.FunctionCallOutputContentItem{
			kind:      .input_image
			image_url: 'img:one'.clone()
			detail:    models.default_image_detail
		},
		models.FunctionCallOutputContentItem{ kind: .input_text, text: 'efgh'.clone() },
		models.FunctionCallOutputContentItem{ kind: .input_audio, audio_url: 'audio:one'.clone() },
		models.FunctionCallOutputContentItem{ kind: .input_text, text: 'ijkl'.clone() },
		models.FunctionCallOutputContentItem{
			kind:      .input_image
			image_url: 'img:two'.clone()
			detail:    models.default_image_detail
		},
	]

	output, original_token_count := formatted_truncate_text_content_items_with_policy(&items,
		TruncationPolicy{ kind: .bytes, limit: 8 })
	assert output == [
		models.FunctionCallOutputContentItem{
			kind: .input_text
			text: 'Warning: truncated output (original token count: 4)\nTotal output lines: 3\n\nabcd…6 chars truncated…ijkl'.clone()
		},
		models.FunctionCallOutputContentItem{
			kind:      .input_image
			image_url: 'img:one'.clone()
			detail:    models.default_image_detail
		},
		models.FunctionCallOutputContentItem{ kind: .input_audio, audio_url: 'audio:one'.clone() },
		models.FunctionCallOutputContentItem{
			kind:      .input_image
			image_url: 'img:two'.clone()
			detail:    models.default_image_detail
		},
	]
	assert original_token_count or { panic('expected original token count') } == 4
}

fn test_formatted_truncate_text_content_items_with_policy_preserves_encrypted_content() {
	items := [
		models.FunctionCallOutputContentItem{ kind: .input_text, text: 'abcdefgh'.clone() },
		models.FunctionCallOutputContentItem{ kind: .encrypted_content, encrypted_content: 'enc_opaque'.clone() },
	]

	output, original_token_count := formatted_truncate_text_content_items_with_policy(&items,
		TruncationPolicy{ kind: .bytes, limit: 2 })
	assert output == [
		models.FunctionCallOutputContentItem{
			kind: .input_text
			text: 'Warning: truncated output (original token count: 2)\nTotal output lines: 1\n\na…6 chars truncated…h'.clone()
		},
		models.FunctionCallOutputContentItem{ kind: .encrypted_content, encrypted_content: 'enc_opaque'.clone() },
	]
	assert original_token_count or { panic('expected original token count') } == 2
}

fn test_truncate_function_output_items_with_policy_omits_audio_over_budget() {
	items := [
		models.FunctionCallOutputContentItem{ kind: .input_text, text: 'abcdefgh'.clone() },
		models.FunctionCallOutputContentItem{ kind: .encrypted_content, encrypted_content: 'enc_opaque'.clone() },
		models.FunctionCallOutputContentItem{ kind: .input_audio, audio_url: 'audio:one'.clone() },
	]

	output := truncate_function_output_items_with_policy(&items,
		TruncationPolicy{ kind: .bytes, limit: 2 }, fn (_ &string) usize { return 1 })
	assert output == [
		models.FunctionCallOutputContentItem{ kind: .input_text, text: 'a…6 chars truncated…h'.clone() },
		models.FunctionCallOutputContentItem{ kind: .encrypted_content, encrypted_content: 'enc_opaque'.clone() },
		models.FunctionCallOutputContentItem{ kind: .input_text, text: '[omitted 1 audio items ...]'.clone() },
	]
}

fn test_truncate_function_output_items_with_policy_charges_audio_against_byte_budget() {
	audio := models.FunctionCallOutputContentItem{ kind: .input_audio, audio_url: 'audio:one'.clone() }
	items := [
		audio.clone(),
		models.FunctionCallOutputContentItem{ kind: .input_text, text: 'abcdefgh'.clone() },
	]

	output := truncate_function_output_items_with_policy(&items,
		TruncationPolicy{ kind: .bytes, limit: 5 }, fn (_ &string) usize { return 1 })
	content := 'abcdefgh'
	assert output == [
		audio,
		models.FunctionCallOutputContentItem{
			kind: .input_text
			text: truncate_text(&content, TruncationPolicy{ kind: .bytes, limit: 1 })
		},
	]
}

fn test_formatted_truncate_text_content_items_with_policy_merges_all_text_for_token_budget() {
	items := [
		models.FunctionCallOutputContentItem{ kind: .input_text, text: 'abcdefgh'.clone() },
		models.FunctionCallOutputContentItem{ kind: .input_text, text: 'ijklmnop'.clone() },
	]

	output, original_token_count := formatted_truncate_text_content_items_with_policy(&items,
		TruncationPolicy{ kind: .tokens, limit: 2 })
	assert output == [models.FunctionCallOutputContentItem{
		kind: .input_text
		text: 'Warning: truncated output (original token count: 5)\nTotal output lines: 2\n\nabcd…3 tokens truncated…mnop'.clone()
	}]
	assert original_token_count or { panic('expected original token count') } == 5
}

fn test_byte_count_conversion_clamps_non_positive_values() {
	assert approx_tokens_from_byte_count_i64( /*bytes*/
	-1) == 0
	assert approx_tokens_from_byte_count_i64( /*bytes*/
	0) == 0
	assert approx_tokens_from_byte_count_i64( /*bytes*/
	5) == 2
}
