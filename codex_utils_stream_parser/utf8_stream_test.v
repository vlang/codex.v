module codex_utils_stream_parser

fn collect_bytes(mut parser Utf8StreamParser[CitationStreamParser, string], chunks &[][]u8) !StreamTextChunk[string] {
	mut all := StreamTextChunk[string]{}
	for index in 0 .. chunks.len {
		next := parser.push_bytes(&(*chunks)[index])!
		all.visible_text += next.visible_text
		extend_stream_values(mut all.extracted, next.extracted)
	}
	tail := parser.finish()!
	all.visible_text += tail.visible_text
	extend_stream_values(mut all.extracted, tail.extracted)
	return all
}

fn test_utf8_stream_parser_handles_split_code_points_across_chunks() {
	chunks := ['A\xc3'.bytes(), '\xa9<oai-mem-citation>\xe4'.bytes(),
		'\xb8\xad</oai-mem-citation>Z'.bytes()]
	mut parser := Utf8StreamParser.new[CitationStreamParser, string](CitationStreamParser.new())
	out := collect_bytes(mut parser, &chunks) or { panic('valid UTF-8 stream should parse: ${err}') }
	assert out.visible_text == 'AéZ'
	assert out.extracted == ['中']
}

fn test_utf8_stream_parser_rolls_back_on_invalid_utf8_chunk() {
	mut parser := Utf8StreamParser.new[CitationStreamParser, string](CitationStreamParser.new())
	first_bytes := [u8(0xc3)]
	first := parser.push_bytes(&first_bytes) or { panic('leading byte may be buffered until next chunk: ${err}') }
	assert first.is_empty()
	invalid := [u8(0x28)]
	if out := parser.push_bytes(&invalid) {
		panic('invalid continuation byte should error, got output: ${out}')
	} else {
		assert err is Utf8StreamParserError
		if err is Utf8StreamParserError {
			assert err == Utf8StreamParserError{ kind: .invalid_utf8, valid_up_to: 0, error_len: 1 }
		}
	}
	second_bytes := [u8(0xa9), `x`]
	second := parser.push_bytes(&second_bytes) or { panic('state should still allow a valid continuation: ${err}') }
	tail := parser.finish() or { panic('stream should finish: ${err}') }
	assert second.visible_text == 'éx'
	assert second.extracted.len == 0
	assert tail.is_empty()
}

fn test_utf8_stream_parser_rolls_back_entire_chunk_when_invalid_byte_follows_valid_prefix() {
	mut parser := Utf8StreamParser.new[CitationStreamParser, string](CitationStreamParser.new())
	invalid := 'ok\xff'.bytes()
	if out := parser.push_bytes(&invalid) {
		panic('invalid byte should error, got output: ${out}')
	} else {
		assert err is Utf8StreamParserError
		if err is Utf8StreamParserError {
			assert err == Utf8StreamParserError{ kind: .invalid_utf8, valid_up_to: 2, error_len: 1 }
		}
	}
	valid := '!'.bytes()
	next := parser.push_bytes(&valid) or { panic('parser should recover after rollback: ${err}') }
	assert next.visible_text == '!'
	assert next.extracted.len == 0
}

fn test_utf8_stream_parser_errors_on_incomplete_code_point_at_eof() {
	mut parser := Utf8StreamParser.new[CitationStreamParser, string](CitationStreamParser.new())
	partial := [u8(0xe2), 0x82]
	out := parser.push_bytes(&partial) or { panic('partial code point should be buffered: ${err}') }
	assert out.is_empty()
	if finished := parser.finish() {
		panic('unfinished code point should error, got output: ${finished}')
	} else {
		assert err is Utf8StreamParserError
		if err is Utf8StreamParserError {
			assert err == Utf8StreamParserError{ kind: .incomplete_utf8_at_eof }
		}
	}
}

fn test_utf8_stream_parser_into_inner_errors_when_partial_code_point_is_buffered() {
	mut parser := Utf8StreamParser.new[CitationStreamParser, string](CitationStreamParser.new())
	partial := [u8(0xc3)]
	out := parser.push_bytes(&partial) or { panic('partial code point should be buffered: ${err}') }
	assert out.is_empty()
	if _ := parser.into_inner() {
		panic('buffered partial code point should be rejected')
	} else {
		assert err is Utf8StreamParserError
		if err is Utf8StreamParserError {
			assert err == Utf8StreamParserError{ kind: .incomplete_utf8_at_eof }
		}
	}
}

fn test_utf8_stream_parser_into_inner_lossy_drops_buffered_partial_code_point() {
	mut parser := Utf8StreamParser.new[CitationStreamParser, string](CitationStreamParser.new())
	partial := [u8(0xc3)]
	out := parser.push_bytes(&partial) or { panic('partial code point should be buffered: ${err}') }
	assert out.is_empty()
	mut inner := parser.into_inner_lossy()
	tail := inner.finish()
	assert tail.is_empty()
}
