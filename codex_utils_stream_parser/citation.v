module codex_utils_stream_parser

import std_iter

// Source: codex-rs/utils/stream-parser/src/citation.rs.
enum CitationTag {
	citation
}

const citation_open = '<oai-mem-citation>'
const citation_close = '</oai-mem-citation>'

// Stream parser for `<oai-mem-citation>...</oai-mem-citation>` tags.
//
// This is a thin convenience wrapper around InlineHiddenTagParser. It returns citation bodies
// as plain strings and omits the citation tags from visible text.
//
// Matching is literal and non-nested. If EOF is reached before a closing
// `</oai-mem-citation>`, the parser auto-closes the tag and returns the buffered body as an
// extracted citation.
pub struct CitationStreamParser {
mut:
	inner InlineHiddenTagParser[CitationTag] = InlineHiddenTagParser.new([InlineTagSpec[CitationTag]{ tag: .citation, open: citation_open, close: citation_close }])
}

pub fn CitationStreamParser.new() CitationStreamParser { return CitationStreamParser{} }

pub fn (mut parser CitationStreamParser) push_str(chunk &string) StreamTextChunk[string] {
	inner := parser.inner.push_str(chunk)
	mut extracted := []string{cap: inner.extracted.len}
	mut tags := std_iter.owned_array(inner.extracted).into_iter()
	for {
		tag := tags.next() or { break }
		extracted << tag.content
	}
	return StreamTextChunk[string]{ visible_text: inner.visible_text, extracted: extracted }
}

pub fn (mut parser CitationStreamParser) finish() StreamTextChunk[string] {
	inner := parser.inner.finish()
	mut extracted := []string{cap: inner.extracted.len}
	mut tags := std_iter.owned_array(inner.extracted).into_iter()
	for {
		tag := tags.next() or { break }
		extracted << tag.content
	}
	return StreamTextChunk[string]{ visible_text: inner.visible_text, extracted: extracted }
}

// Strip citation tags from a complete string and return `(visible_text, citations)`.
//
// This uses CitationStreamParser internally, so it inherits the same semantics:
// literal, non-nested matching and auto-closing unterminated citations at EOF.
pub fn strip_citations(text &string) (string, []string) {
	mut parser := CitationStreamParser.new()
	mut out := parser.push_str(text)
	tail := parser.finish()
	out.visible_text += tail.visible_text
	extend_stream_values(mut out.extracted, tail.extracted)
	return out.visible_text, out.extracted
}
