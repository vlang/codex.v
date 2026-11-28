module codex_utils_stream_parser

import math

// Source: codex-rs/utils/stream-parser/src/inline_hidden_tag.rs.

// One hidden inline tag extracted by InlineHiddenTagParser.
pub struct ExtractedInlineTag[T] {
pub:
	tag     T
	content string
}

pub fn (tag &ExtractedInlineTag[T]) clone[T]() ExtractedInlineTag[T] {
	return ExtractedInlineTag[T]{ tag: clone_stream_value(&tag.tag), content: tag.content.clone() }
}

// Literal tag specification used by InlineHiddenTagParser.
// Rust's static string references use owned V strings because V cannot express
// the static lifetime. Cloning this specification therefore also copies them.
pub struct InlineTagSpec[T] {
pub:
	tag   T
	open  string
	close string
}

pub fn (spec &InlineTagSpec[T]) clone[T]() InlineTagSpec[T] {
	return InlineTagSpec[T]{ tag: clone_stream_value(&spec.tag), open: spec.open.clone(), close: spec.close.clone() }
}

struct ActiveTag[T] {
mut:
	tag     T
	close   string
	content string
}

fn (tag &ActiveTag[T]) clone[T]() ActiveTag[T] {
	return ActiveTag[T]{ tag: clone_stream_value(&tag.tag), close: tag.close.clone(), content: tag.content.clone() }
}

// Generic streaming parser that hides configured inline tags and extracts their contents.
//
// Example:
// - input: `hello <oai-mem-citation>doc A</oai-mem-citation> world`
// - visible output: `hello  world`
// - extracted: `["doc A"]`
//
// Matching is literal and non-nested. If EOF is reached while a tag is still open, the parser
// auto-closes it and returns the buffered content as extracted data.
pub struct InlineHiddenTagParser[T] {
mut:
	specs   []InlineTagSpec[T]
	pending string
	// Empty/one-element storage represents Option<ActiveTag<T>>. V's generic
	// resource Option cannot be mutably borrowed/taken reliably. This permits
	// pop to move the payload without cloning or constructing a default T;
	// Rust only requires Clone + Eq, not Default. At most one element is stored.
	active []ActiveTag[T]
}

// Create a parser for one or more hidden inline tags.
pub fn InlineHiddenTagParser.new[T](specs []InlineTagSpec[T]) InlineHiddenTagParser[T] {
	assert specs.len > 0, 'InlineHiddenTagParser requires at least one tag spec'
	for i in 0 .. specs.len {
		assert specs[i].open.len > 0, 'InlineHiddenTagParser requires non-empty open delimiters'
		assert specs[i].close.len > 0, 'InlineHiddenTagParser requires non-empty close delimiters'
	}
	return InlineHiddenTagParser[T]{ specs: specs }
}

struct OpenTagMatch {
	pos   int
	index int
}

fn (parser &InlineHiddenTagParser[T]) find_next_open[T]() ?OpenTagMatch {
	mut found := false
	mut best_pos := 0
	mut best_len := 0
	mut best_index := 0
	for index in 0 .. parser.specs.len {
		spec := &parser.specs[index]
		if pos := parser.pending.index(spec.open) {
			// Source min_by: position ascending, opener length descending,
			// then specification index ascending.
			if !found || pos < best_pos || (pos == best_pos && spec.open.len > best_len)
				|| (pos == best_pos && spec.open.len == best_len && index < best_index) {
				found = true
				best_pos = pos
				best_len = spec.open.len
				best_index = index
			}
		}
	}
	if !found { return none }
	return OpenTagMatch{ pos: best_pos, index: best_index }
}

fn (parser &InlineHiddenTagParser[T]) max_open_prefix_suffix_len[T]() int {
	mut longest := 0
	for index in 0 .. parser.specs.len {
		longest = math.max(longest, longest_suffix_prefix_len(&parser.pending, &parser.specs[index].open))
	}
	return longest
}

fn push_visible_prefix[T](mut out StreamTextChunk[ExtractedInlineTag[T]], pending &string) {
	if pending.len > 0 { out.visible_text += *pending }
}

fn (mut parser InlineHiddenTagParser[T]) drain_visible_to_suffix_match[T](mut out StreamTextChunk[ExtractedInlineTag[T]], keep_suffix_len int) {
	take := math.max(parser.pending.len - keep_suffix_len, 0)
	if take == 0 { return }
	prefix := parser.pending[..take]
	push_visible_prefix(mut out, &prefix)
	// String::drain retains its allocation in Rust. V has no in-place string
	// drain, so the retained substring must own its replacement storage.
	parser.pending = parser.pending[take..].clone()
}

pub fn (mut parser InlineHiddenTagParser[T]) push_str[T](chunk &string) StreamTextChunk[ExtractedInlineTag[T]] {
	parser.pending += *chunk
	mut out := StreamTextChunk[ExtractedInlineTag[T]]{}
	for {
		if parser.active.len > 0 {
			if close_idx := parser.pending.index(parser.active[0].close) {
				mut active := parser.active.pop()
				active.content += parser.pending[..close_idx]
				close_len := active.close.len
				out.extracted << ExtractedInlineTag[T]{ tag: active.tag, content: active.content }
				parser.pending = parser.pending[close_idx + close_len..].clone()
				continue
			}
			keep := longest_suffix_prefix_len(&parser.pending, &parser.active[0].close)
			take := math.max(parser.pending.len - keep, 0)
			if take > 0 {
				if parser.active.len > 0 { parser.active[0].content += parser.pending[..take] }
				parser.pending = parser.pending[take..].clone()
			}
			break
		}
		if next := parser.find_next_open() {
			prefix := parser.pending[..next.pos]
			push_visible_prefix(mut out, &prefix)
			spec := &parser.specs[next.index]
			open_len := spec.open.len
			parser.pending = parser.pending[next.pos + open_len..].clone()
			parser.active << ActiveTag[T]{ tag: clone_stream_value(&spec.tag), close: spec.close.clone() }
			continue
		}
		keep := parser.max_open_prefix_suffix_len()
		parser.drain_visible_to_suffix_match(mut out, keep)
		break
	}
	return out
}

pub fn (mut parser InlineHiddenTagParser[T]) finish[T]() StreamTextChunk[ExtractedInlineTag[T]] {
	mut out := StreamTextChunk[ExtractedInlineTag[T]]{}
	if parser.active.len > 0 {
		mut active := parser.active.pop()
		if parser.pending.len > 0 {
			active.content += parser.pending
			parser.pending = ''
		}
		out.extracted << ExtractedInlineTag[T]{ tag: active.tag, content: active.content }
		return out
	}
	if parser.pending.len > 0 {
		out.visible_text += parser.pending
		parser.pending = ''
	}
	return out
}

fn longest_suffix_prefix_len(s &string, needle &string) int {
	max_len := math.min(s.len, math.max(needle.len - 1, 0))
	for k := max_len; k >= 1; k-- {
		// str::is_char_boundary: a position at the string end or a byte that
		// is not a UTF-8 continuation byte is a scalar boundary.
		if (k == needle.len || ((*needle)[k] & 0xc0) != 0x80) && s.ends_with((*needle)[..k]) {
			return k
		}
	}
	return 0
}
