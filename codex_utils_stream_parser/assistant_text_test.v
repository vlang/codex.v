module codex_utils_stream_parser

fn test_parses_citations_across_seed_and_delta_boundaries() {
	mut parser := AssistantTextStreamParser.new(false)
	seed := 'hello <oai-mem-citation>doc'
	delta := '1</oai-mem-citation> world'
	seeded := parser.push_str(&seed)
	parsed := parser.push_str(&delta)
	tail := parser.finish()
	assert seeded.visible_text == 'hello '
	assert seeded.citations == []string{}
	assert parsed.visible_text == ' world'
	assert parsed.citations == ['doc1']
	assert tail.visible_text == ''
	assert tail.citations == []string{}
}

fn test_parses_plan_segments_after_citation_stripping() {
	mut parser := AssistantTextStreamParser.new(true)
	seed := 'Intro\n<proposed'
	delta := '_plan>\n- step <oai-mem-citation>doc</oai-mem-citation>\n'
	tail_text := '</proposed_plan>\nOutro'
	seeded := parser.push_str(&seed)
	parsed := parser.push_str(&delta)
	tail := parser.push_str(&tail_text)
	finish := parser.finish()
	assert seeded.visible_text == 'Intro\n'
	assert seeded.plan_segments == [ProposedPlanSegment{ kind: .normal, text: 'Intro\n' }]
	assert parsed.visible_text == ''
	assert parsed.citations == ['doc']
	assert parsed.plan_segments == [ProposedPlanSegment{ kind: .proposed_plan_start },
		ProposedPlanSegment{ kind: .proposed_plan_delta, text: '- step \n' }]
	assert tail.visible_text == 'Outro'
	assert tail.plan_segments == [ProposedPlanSegment{ kind: .proposed_plan_end },
		ProposedPlanSegment{ kind: .normal, text: 'Outro' }]
	assert finish.is_empty()
}
