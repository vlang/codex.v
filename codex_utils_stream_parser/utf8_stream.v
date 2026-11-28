module codex_utils_stream_parser

// Source: codex-rs/utils/stream-parser/src/utf8_stream.rs.
pub enum Utf8StreamParserErrorKind {
	invalid_utf8
	incomplete_utf8_at_eof
}

// Error returned by Utf8StreamParser when streamed bytes are not valid UTF-8.
pub struct Utf8StreamParserError {
pub:
	// invalid_utf8: the provided bytes contain an invalid UTF-8 sequence.
	// incomplete_utf8_at_eof: EOF was reached with a buffered partial code point.
	kind Utf8StreamParserErrorKind
	// Byte offset in the parser's buffered bytes where decoding failed.
	valid_up_to int
	// Length in bytes of the invalid sequence.
	error_len int
}

pub fn (err Utf8StreamParserError) msg() string {
	return match err.kind {
		.invalid_utf8 {
			'invalid UTF-8 in streamed bytes at offset ${err.valid_up_to} (error length ${err.error_len})'
		}
		.incomplete_utf8_at_eof { 'incomplete UTF-8 code point at end of stream' }
	}
}

pub fn (err Utf8StreamParserError) str() string { return err.msg() }

pub fn (err Utf8StreamParserError) code() int { return 0 }

pub fn (err Utf8StreamParserError) clone() Utf8StreamParserError { return err }

// Wraps a StreamTextParser and accepts raw bytes, buffering partial UTF-8 code points.
//
// This is useful when upstream data arrives as &[u8] and a code point may be split across
// chunk boundaries (for example 0xC3 followed by 0xA9 for é).
// V carries P::Extracted as the second generic parameter T.
pub struct Utf8StreamParser[P, T] {
mut:
	inner        P
	pending_utf8 []u8
}

pub fn Utf8StreamParser.new[P, T](inner P) Utf8StreamParser[P, T] {
	return Utf8StreamParser[P, T]{ inner: inner }
}

// Feed a raw byte chunk.
//
// If the chunk contains invalid UTF-8, this returns an error and rolls back the entire
// pushed chunk so callers can decide how to recover without the inner parser seeing a partial
// prefix from that chunk.
pub fn (mut parser Utf8StreamParser[P, T]) push_bytes[P, T](chunk &[]u8) !StreamTextChunk[T] {
	old_len := parser.pending_utf8.len
	parser.pending_utf8 << *chunk
	if err := rust_run_utf8_validation(&parser.pending_utf8) {
		if error_len := err.invalid_sequence_len() {
			parser.pending_utf8.trim(old_len)
			return Utf8StreamParserError{ kind: .invalid_utf8, valid_up_to: err.valid_prefix_len(), error_len: error_len }
		}
		valid_up_to := err.valid_prefix_len()
		if valid_up_to == 0 { return StreamTextChunk[T]{} }
		prefix := parser.pending_utf8[..valid_up_to]
		if prefix_err := rust_run_utf8_validation(&prefix) {
			parser.pending_utf8.trim(old_len)
			error_len := prefix_err.invalid_sequence_len() or { 0 }
			return Utf8StreamParserError{ kind: .invalid_utf8, valid_up_to: prefix_err.valid_prefix_len(), error_len: error_len }
		}
		// V strings cannot borrow Vec bytes. This conversion owns its temporary
		// string until the inner parser finishes borrowing it.
		text := prefix.bytestr()
		out := parser.inner.push_str(&text)
		parser.pending_utf8.delete_many(0, valid_up_to)
		return out
	}
	text := parser.pending_utf8.bytestr()
	out := parser.inner.push_str(&text)
	parser.pending_utf8.clear()
	return out
}

pub fn (mut parser Utf8StreamParser[P, T]) finish[P, T]() !StreamTextChunk[T] {
	if parser.pending_utf8.len > 0 {
		if err := rust_run_utf8_validation(&parser.pending_utf8) {
			if error_len := err.invalid_sequence_len() {
				return Utf8StreamParserError{ kind: .invalid_utf8, valid_up_to: err.valid_prefix_len(), error_len: error_len }
			}
			return Utf8StreamParserError{ kind: .incomplete_utf8_at_eof }
		}
	}
	mut out := StreamTextChunk[T]{}
	if parser.pending_utf8.len > 0 {
		if err := rust_run_utf8_validation(&parser.pending_utf8) {
			error_len := err.invalid_sequence_len() or { 0 }
			return Utf8StreamParserError{ kind: .invalid_utf8, valid_up_to: err.valid_prefix_len(), error_len: error_len }
		}
		text := parser.pending_utf8.bytestr()
		out = parser.inner.push_str(&text)
		parser.pending_utf8.clear()
	}
	tail := parser.inner.finish()
	out.visible_text += tail.visible_text
	extend_stream_values(mut out.extracted, tail.extracted)
	return out
}

// Return the wrapped parser if no undecoded UTF-8 bytes are buffered.
//
// Use finish first if you want to flush buffered text into the wrapped parser.
pub fn (parser Utf8StreamParser[P, T]) into_inner[P, T]() !P {
	if parser.pending_utf8.len == 0 { return parser.inner }
	if err := rust_run_utf8_validation(&parser.pending_utf8) {
		if error_len := err.invalid_sequence_len() {
			return Utf8StreamParserError{ kind: .invalid_utf8, valid_up_to: err.valid_prefix_len(), error_len: error_len }
		}
		return Utf8StreamParserError{ kind: .incomplete_utf8_at_eof }
	}
	return parser.inner
}

// Return the wrapped parser without validating or flushing buffered undecoded bytes.
//
// This may drop a partial UTF-8 code point that was buffered across chunk boundaries.
pub fn (parser Utf8StreamParser[P, T]) into_inner_lossy[P, T]() P { return parser.inner }
