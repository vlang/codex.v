module codex_utils_stream_parser

fn collect_plan_chunks(mut parser ProposedPlanParser, chunks &[]string) StreamTextChunk[ProposedPlanSegment] {
	mut all := StreamTextChunk[ProposedPlanSegment]{}
	for index in 0 .. chunks.len {
		next := parser.push_str(&(*chunks)[index])
		all.visible_text += next.visible_text
		extend_stream_values(mut all.extracted, next.extracted)
	}
	tail := parser.finish()
	all.visible_text += tail.visible_text
	extend_stream_values(mut all.extracted, tail.extracted)
	return all
}

fn test_streams_proposed_plan_segments_and_visible_text() {
	mut parser := ProposedPlanParser.new()
	chunks := ['Intro text\n<prop', 'osed_plan>\n- step 1\n', '</proposed_plan>\nOutro']
	out := collect_plan_chunks(mut parser, &chunks)
	assert out.visible_text == 'Intro text\nOutro'
	assert out.extracted == [
		ProposedPlanSegment{ kind: .normal, text: 'Intro text\n' },
		ProposedPlanSegment{ kind: .proposed_plan_start },
		ProposedPlanSegment{ kind: .proposed_plan_delta, text: '- step 1\n' },
		ProposedPlanSegment{ kind: .proposed_plan_end },
		ProposedPlanSegment{ kind: .normal, text: 'Outro' },
	]
}

fn test_preserves_non_tag_lines() {
	mut parser := ProposedPlanParser.new()
	chunks := ['  <proposed_plan> extra\n']
	out := collect_plan_chunks(mut parser, &chunks)
	assert out.visible_text == '  <proposed_plan> extra\n'
	assert out.extracted == [ProposedPlanSegment{ kind: .normal, text: '  <proposed_plan> extra\n' }]
}

fn test_closes_unterminated_plan_block_on_finish() {
	mut parser := ProposedPlanParser.new()
	chunks := ['<proposed_plan>\n- step 1\n']
	out := collect_plan_chunks(mut parser, &chunks)
	assert out.visible_text == ''
	assert out.extracted == [ProposedPlanSegment{ kind: .proposed_plan_start },
		ProposedPlanSegment{ kind: .proposed_plan_delta, text: '- step 1\n' },
		ProposedPlanSegment{ kind: .proposed_plan_end }]
}

fn test_strips_proposed_plan_blocks_from_text() {
	text := 'before\n<proposed_plan>\n- step\n</proposed_plan>\nafter'
	assert strip_proposed_plan_blocks(&text) == 'before\nafter'
}

fn test_extracts_proposed_plan_text() {
	text := 'before\n<proposed_plan>\n- step\n</proposed_plan>\nafter'
	assert extract_proposed_plan_text(&text) or { panic('expected proposed plan text') } == '- step\n'
}
