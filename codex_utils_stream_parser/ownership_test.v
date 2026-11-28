module codex_utils_stream_parser

struct NonDefaultTag {
	value string = cannot_default_tag()
}

fn cannot_default_tag() string { panic('a tag requires no default value in Rust') }

fn (tag &NonDefaultTag) clone() NonDefaultTag { return NonDefaultTag{ value: tag.value.clone() } }

fn test_inline_parser_does_not_require_a_default_tag_value() {
	mut input := '<tag>body</tag>'
	$if ownership ? {
		input = input.to_owned()
	}
	mut parser := InlineHiddenTagParser.new([InlineTagSpec[NonDefaultTag]{ tag: NonDefaultTag{ value: 'tag' }, open: '<tag>', close: '</tag>' }])
	first := parser.push_str(&input)
	second := parser.push_str(&input)
	assert first == second
	assert first.extracted == [ExtractedInlineTag[NonDefaultTag]{ tag: NonDefaultTag{ value: 'tag' }, content: 'body' }]
	assert parser.finish().is_empty()
	assert input == '<tag>body</tag>'
}

fn test_stream_parsers_borrow_heap_text_and_keep_extracted_values_owned() {
	mut input := 'before<oai-mem-citation>source</oai-mem-citation>after'
	mut plan_input := 'Intro\n<proposed_plan>\n- step <oai-mem-citation>doc</oai-mem-citation>\n</proposed_plan>\nOutro'
	mut tag_name := 'owned tag'
	$if ownership ? {
		input = input.to_owned()
		plan_input = plan_input.to_owned()
		tag_name = tag_name.to_owned()
	}
	mut citation := CitationStreamParser.new()
	first := citation.push_str(&input)
	second := citation.push_str(&input)
	assert first == second
	assert first.visible_text == 'beforeafter'
	assert first.extracted == ['source']
	assert citation.finish().is_empty()
	assert input == 'before<oai-mem-citation>source</oai-mem-citation>after'
	mut assistant := AssistantTextStreamParser.new(true)
	for _ in 0 .. 3 {
		out := assistant.push_str(&plan_input)
		assert out.visible_text == 'Intro\nOutro'
		assert out.citations == ['doc']
		assert assistant.finish().is_empty()
	}
	assert plan_input == 'Intro\n<proposed_plan>\n- step <oai-mem-citation>doc</oai-mem-citation>\n</proposed_plan>\nOutro'
	mut inline := InlineHiddenTagParser.new([InlineTagSpec[string]{ tag: tag_name.clone(), open: '<oai-mem-citation>', close: '</oai-mem-citation>' }])
	for _ in 0 .. 3 {
		out := inline.push_str(&input)
		assert out.visible_text == 'beforeafter'
		assert out.extracted == [ExtractedInlineTag[string]{ tag: 'owned tag', content: 'source' }]
		assert inline.finish().is_empty()
	}
	assert tag_name == 'owned tag'
	assert input == 'before<oai-mem-citation>source</oai-mem-citation>after'
}

fn test_utf8_wrapper_borrows_reusable_bytes_for_distinct_payload_types() {
	bytes := 'Intro\n<proposed_plan>\n- step\n</proposed_plan>\nOutro'.bytes()
	mut parser := Utf8StreamParser.new[ProposedPlanParser, ProposedPlanSegment](ProposedPlanParser.new())
	for _ in 0 .. 3 {
		out := parser.push_bytes(&bytes) or { panic(err) }
		assert out.visible_text == 'Intro\nOutro'
		assert out.extracted == [
			ProposedPlanSegment{ kind: .normal, text: 'Intro\n' },
			ProposedPlanSegment{ kind: .proposed_plan_start },
			ProposedPlanSegment{ kind: .proposed_plan_delta, text: '- step\n' },
			ProposedPlanSegment{ kind: .proposed_plan_end },
			ProposedPlanSegment{ kind: .normal, text: 'Outro' },
		]
		assert (parser.finish() or { panic(err) }).is_empty()
	}
	assert bytes.bytestr() == 'Intro\n<proposed_plan>\n- step\n</proposed_plan>\nOutro'
}

fn test_generic_stream_text_interface_preserves_borrows() {
	mut text := 'a<oai-mem-citation>b</oai-mem-citation>c'
	$if ownership ? {
		text = text.to_owned()
	}
	mut parser := StreamTextParser[string](CitationStreamParser.new())
	for _ in 0 .. 3 {
		out := parser.push_str(&text)
		assert out.visible_text == 'ac'
		assert out.extracted == ['b']
		assert parser.finish().is_empty()
	}
	assert text == 'a<oai-mem-citation>b</oai-mem-citation>c'
}
