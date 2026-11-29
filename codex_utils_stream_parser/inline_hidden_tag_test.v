module codex_utils_stream_parser

import os
import io.util

enum InlineTestTag {
	a
	b
}

fn collect_inline_chunks(mut parser InlineHiddenTagParser[InlineTestTag], chunks &[]string) StreamTextChunk[ExtractedInlineTag[InlineTestTag]] {
	mut all := StreamTextChunk[ExtractedInlineTag[InlineTestTag]]{}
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

fn test_generic_inline_parser_supports_multiple_tag_types() {
	mut parser := InlineHiddenTagParser.new([
		InlineTagSpec[InlineTestTag]{ tag: .a, open: '<a>', close: '</a>' },
		InlineTagSpec[InlineTestTag]{ tag: .b, open: '<b>', close: '</b>' },
	])
	chunks := ['1<a>x</a>2<b>y</b>3']
	out := collect_inline_chunks(mut parser, &chunks)
	assert out.visible_text == '123'
	assert out.extracted.len == 2
	assert out.extracted[0].tag == .a
	assert out.extracted[0].content == 'x'
	assert out.extracted[1].tag == .b
	assert out.extracted[1].content == 'y'
}

fn test_generic_inline_parser_supports_non_ascii_tag_delimiters() {
	mut parser := InlineHiddenTagParser.new([InlineTagSpec[InlineTestTag]{ tag: .a, open: '<é>', close: '</é>' }])
	chunks := ['a<', 'é>中</', 'é>b']
	out := collect_inline_chunks(mut parser, &chunks)
	assert out.visible_text == 'ab'
	assert out.extracted.len == 1
	assert out.extracted[0].tag == .a
	assert out.extracted[0].content == '中'
}

fn test_generic_inline_parser_prefers_longest_opener_at_same_offset() {
	mut parser := InlineHiddenTagParser.new([
		InlineTagSpec[InlineTestTag]{ tag: .a, open: '<a>', close: '</a>' },
		InlineTagSpec[InlineTestTag]{ tag: .b, open: '<ab>', close: '</ab>' },
	])
	chunks := ['x<ab>y</ab>z']
	out := collect_inline_chunks(mut parser, &chunks)
	assert out.visible_text == 'xz'
	assert out.extracted.len == 1
	assert out.extracted[0].tag == .b
	assert out.extracted[0].content == 'y'
}

fn test_generic_inline_parser_rejects_empty_open_delimiter() {
	// Rust's should_panic runs the original constructor assertion in a child
	// process, because V has no recoverable panic test attribute.
	mode := 'open'
	result := run_invalid_tag_fixture(&mode)
	assert result.exit_code != 0
	assert result.output.contains('non-empty open delimiters'), result.output
}

fn test_generic_inline_parser_rejects_empty_close_delimiter() {
	mode := 'close'
	result := run_invalid_tag_fixture(&mode)
	assert result.exit_code != 0
	assert result.output.contains('non-empty close delimiters'), result.output
}

fn run_invalid_tag_fixture(mode &string) os.Result {
	dir := util.temp_dir(pattern: 'codex-stream-parser-panic-') or { panic(err) }
	defer { os.rmdir_all(dir.clone()) or {} }
	source := os.join_path(dir.clone(), 'invalid_tags.v')
	os.cp('${@VMODROOT}/codex_utils_stream_parser/testdata/invalid_tags.v.txt', source.clone()) or { panic(err) }
	// V's ownership helper changes @VEXE to its internal executable. The
	// compiler preserves its primary driver path in this compile-time variable.
	primary := $env('V3_PRIMARY_VEXE')
	compiler := if primary.len > 0 { primary } else { @VEXE }
	return os.exec([compiler, '-path', '${@VMODROOT}|@vlib', 'run', source, mode.clone()])
}
