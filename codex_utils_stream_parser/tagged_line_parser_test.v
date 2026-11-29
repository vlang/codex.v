module codex_utils_stream_parser

enum LineTestTag {
	block
}

fn line_test_parser() TaggedLineParser[LineTestTag] {
	return TaggedLineParser.new([TagSpec[LineTestTag]{ open: '<tag>', close: '</tag>', tag: .block }])
}

fn test_buffers_prefix_until_tag_is_decided() {
	mut parser := line_test_parser()
	first := '<t'
	second := 'ag>\nline\n</tag>\n'
	mut segments := parser.parse(&first)
	extend_stream_values(mut segments, parser.parse(&second))
	extend_stream_values(mut segments, parser.finish())
	assert segments == [
		TaggedLineSegment[LineTestTag]{ kind: .tag_start, tag: .block },
		TaggedLineSegment[LineTestTag]{ kind: .tag_delta, tag: .block, text: 'line\n' },
		TaggedLineSegment[LineTestTag]{ kind: .tag_end, tag: .block },
	]
}

fn test_rejects_tag_lines_with_extra_text() {
	mut parser := line_test_parser()
	text := '<tag> extra\n'
	mut segments := parser.parse(&text)
	extend_stream_values(mut segments, parser.finish())
	assert segments == [TaggedLineSegment[LineTestTag]{ kind: .normal, text: '<tag> extra\n' }]
}
