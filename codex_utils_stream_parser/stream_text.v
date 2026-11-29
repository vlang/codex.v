module codex_utils_stream_parser

import std_iter

// Incremental parser result for one pushed chunk (or final flush).
// Source: codex-rs/utils/stream-parser/src/stream_text.rs.
pub struct StreamTextChunk[T] {
pub mut:
	// Text safe to render immediately.
	visible_text string
	// Hidden payloads extracted from the chunk.
	extracted []T
}

// Returns true when no visible text or extracted payloads were produced.
pub fn (chunk &StreamTextChunk[T]) is_empty[T]() bool {
	return chunk.visible_text.len == 0 && chunk.extracted.len == 0
}

pub fn (chunk &StreamTextChunk[T]) clone[T]() StreamTextChunk[T] {
	mut extracted := []T{cap: chunk.extracted.len}
	for i in 0 .. chunk.extracted.len {
		extracted << clone_stream_value(&chunk.extracted[i])
	}
	return StreamTextChunk[T]{ visible_text: chunk.visible_text.clone(), extracted: extracted }
}

// Trait for parsers that consume streamed text and emit visible text plus extracted payloads.
// V spells Rust's associated Extracted type as the interface parameter T.
// T is the payload extracted by this parser (for example a citation body).
pub interface StreamTextParser[T] {
	// Feed a new text chunk.
mut:
	push_str(chunk &string) StreamTextChunk[T]
	// Flush any buffered state at end-of-stream (or end-of-item).
	finish() StreamTextChunk[T]
}

// Rust's Clone bound is an explicit clone method for resource-bearing V values;
// Copy scalars and enums remain ordinary value copies.
fn clone_stream_value[T](value &T) T {
	$if T is $enum || T is $int || T is bool || T is $float {
		return *value
	} $else {
		return value.clone()
	}
}

// Vec::extend consumes its items. Use the existing IntoIterator translation to
// preserve that boundary instead of V's cloning array-value iteration.
fn extend_stream_values[T](mut output []T, values []T) {
	mut iter := std_iter.owned_array(values).into_iter()
	for {
		value := iter.next() or { break }
		output << value
	}
}
