module codex_utils_stream_parser

fn collect_citation_chunks(mut parser CitationStreamParser, chunks &[]string) StreamTextChunk[string] {
	mut all := StreamTextChunk[string]{}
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

fn test_citation_parser_streams_across_chunk_boundaries() {
	mut parser := CitationStreamParser.new()
	chunks := ['Hello <oai-mem-', 'citation>source A</oai-mem-', 'citation> world']
	out := collect_citation_chunks(mut parser, &chunks)
	assert out.visible_text == 'Hello  world'
	assert out.extracted == ['source A']
}

fn test_citation_parser_buffers_partial_open_tag_prefix() {
	mut parser := CitationStreamParser.new()
	first_text := 'abc <oai-mem-'
	first := parser.push_str(&first_text)
	assert first.visible_text == 'abc '
	assert first.extracted == []string{}
	second_text := 'citation>x</oai-mem-citation>z'
	second := parser.push_str(&second_text)
	tail := parser.finish()
	assert second.visible_text == 'z'
	assert second.extracted == ['x']
	assert tail.is_empty()
}

fn test_citation_parser_auto_closes_unterminated_tag_on_finish() {
	mut parser := CitationStreamParser.new()
	chunks := ['x<oai-mem-citation>source']
	out := collect_citation_chunks(mut parser, &chunks)
	assert out.visible_text == 'x'
	assert out.extracted == ['source']
}

fn test_citation_parser_preserves_partial_open_tag_at_eof_if_not_a_full_tag() {
	mut parser := CitationStreamParser.new()
	chunks := ['hello <oai-mem-']
	out := collect_citation_chunks(mut parser, &chunks)
	assert out.visible_text == 'hello <oai-mem-'
	assert out.extracted == []string{}
}

fn test_strip_citations_collects_all_citations() {
	text := 'a<oai-mem-citation>one</oai-mem-citation>b<oai-mem-citation>two</oai-mem-citation>c'
	visible, citations := strip_citations(&text)
	assert visible == 'abc'
	assert citations == ['one', 'two']
}

fn test_strip_citations_auto_closes_unterminated_citation_at_eof() {
	text := 'x<oai-mem-citation>y'
	visible, citations := strip_citations(&text)
	assert visible == 'x'
	assert citations == ['y']
}

fn test_citation_parser_does_not_support_nested_tags() {
	text := 'a<oai-mem-citation>x<oai-mem-citation>y</oai-mem-citation>z</oai-mem-citation>b'
	visible, citations := strip_citations(&text)
	assert visible == 'az</oai-mem-citation>b'
	assert citations == ['x<oai-mem-citation>y']
}
