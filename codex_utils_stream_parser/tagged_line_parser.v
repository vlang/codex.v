module codex_utils_stream_parser

// Line-based tag block parsing for streamed text.
//
// The parser buffers each line until it can disprove that the line is a tag,
// which is required for tags that must appear alone on a line.
// Source: codex-rs/utils/stream-parser/src/tagged_line_parser.rs.

// The same Unicode White_Space set used by Rust str::trim_start/trim_end.
const stream_whitespace = '\u0009\u000a\u000b\u000c\u000d\u0020\u0085\u00a0\u1680\u2000\u2001\u2002\u2003\u2004\u2005\u2006\u2007\u2008\u2009\u200a\u2028\u2029\u202f\u205f\u3000'

struct TagSpec[T] {
	open  string
	close string
	tag   T
}

fn (spec &TagSpec[T]) clone[T]() TagSpec[T] {
	// As with InlineTagSpec, the source's static string references require
	// owned V copies when cloning the containing specification.
	return TagSpec[T]{ open: spec.open.clone(), close: spec.close.clone(), tag: spec.tag }
}

enum TaggedLineSegmentKind {
	normal
	tag_start
	tag_delta
	tag_end
}

struct TaggedLineSegment[T] {
mut:
	kind TaggedLineSegmentKind
	tag  T
	text string
}

fn (segment &TaggedLineSegment[T]) clone[T]() TaggedLineSegment[T] {
	return TaggedLineSegment[T]{ kind: segment.kind, tag: segment.tag, text: segment.text.clone() }
}

// Stateful line parser that splits input into normal text vs tag blocks.
struct TaggedLineParser[T] {
mut:
	specs          []TagSpec[T]
	active_tag     T
	has_active_tag bool // Explicit Option<T> avoids V generic optional equality C-generation failures.
	detect_tag     bool
	line_buffer    string
}

fn TaggedLineParser.new[T](specs []TagSpec[T]) TaggedLineParser[T] {
	return TaggedLineParser[T]{ specs: specs, detect_tag: true }
}

fn (mut parser TaggedLineParser[T]) parse[T](delta &string) []TaggedLineSegment[T] {
	mut segments := []TaggedLineSegment[T]{}
	mut run := ''
	for ch in delta.runes() {
		if parser.detect_tag {
			if run.len > 0 {
				taken := take_stream_value(mut run)
				parser.push_text(taken, mut segments)
			}
			parser.line_buffer += ch.str()
			if ch == `\n` {
				parser.finish_line(mut segments)
				continue
			}
			slug := parser.line_buffer.trim_left(stream_whitespace)
			if slug.len == 0 || parser.is_tag_prefix(&slug) { continue }
			buffered := take_stream_value(mut parser.line_buffer)
			parser.detect_tag = false
			parser.push_text(buffered, mut segments)
			continue
		}
		run += ch.str()
		if ch == `\n` {
			taken := take_stream_value(mut run)
			parser.push_text(taken, mut segments)
			parser.detect_tag = true
		}
	}
	if run.len > 0 { parser.push_text(run, mut segments) }
	return segments
}

fn (mut parser TaggedLineParser[T]) finish[T]() []TaggedLineSegment[T] {
	mut segments := []TaggedLineSegment[T]{}
	if parser.line_buffer.len > 0 {
		buffered := take_stream_value(mut parser.line_buffer)
		without_newline := if buffered.ends_with('\n') {
			buffered[..buffered.len - 1]
		} else {
			buffered
		}
		slug := without_newline.trim(stream_whitespace)
		open := parser.match_open(&slug)
		close := parser.match_close(&slug)
		if tag := open {
			if !parser.has_active_tag {
				push_segment(mut segments, TaggedLineSegment[T]{ kind: .tag_start, tag: tag })
				parser.active_tag = tag
				parser.has_active_tag = true
			} else if close_tag := close {
				if parser.has_active_tag && parser.active_tag == close_tag {
					push_segment(mut segments, TaggedLineSegment[T]{ kind: .tag_end, tag: close_tag })
					parser.has_active_tag = false
				} else {
					parser.push_text(buffered, mut segments)
				}
			} else {
				parser.push_text(buffered, mut segments)
			}
		} else if tag := close {
			if parser.has_active_tag && parser.active_tag == tag {
				push_segment(mut segments, TaggedLineSegment[T]{ kind: .tag_end, tag: tag })
				parser.has_active_tag = false
			} else {
				parser.push_text(buffered, mut segments)
			}
		} else {
			parser.push_text(buffered, mut segments)
		}
	}
	if parser.has_active_tag {
		tag := parser.active_tag
		parser.has_active_tag = false
		push_segment(mut segments, TaggedLineSegment[T]{ kind: .tag_end, tag: tag })
	}
	parser.detect_tag = true
	return segments
}

fn (mut parser TaggedLineParser[T]) finish_line[T](mut segments []TaggedLineSegment[T]) {
	line := take_stream_value(mut parser.line_buffer)
	without_newline := if line.ends_with('\n') { line[..line.len - 1] } else { line }
	slug := without_newline.trim(stream_whitespace)
	if tag := parser.match_open(&slug) {
		if !parser.has_active_tag {
			push_segment(mut segments, TaggedLineSegment[T]{ kind: .tag_start, tag: tag })
			parser.active_tag = tag
			parser.has_active_tag = true
			parser.detect_tag = true
			return
		}
	}
	if tag := parser.match_close(&slug) {
		if parser.has_active_tag && parser.active_tag == tag {
			push_segment(mut segments, TaggedLineSegment[T]{ kind: .tag_end, tag: tag })
			parser.has_active_tag = false
			parser.detect_tag = true
			return
		}
	}
	parser.detect_tag = true
	parser.push_text(line, mut segments)
}

fn (parser &TaggedLineParser[T]) push_text[T](text string, mut segments []TaggedLineSegment[T]) {
	if parser.has_active_tag {
		tag := parser.active_tag
		push_segment(mut segments, TaggedLineSegment[T]{ kind: .tag_delta, tag: tag, text: text })
	} else {
		push_segment(mut segments, TaggedLineSegment[T]{ kind: .normal, text: text })
	}
}

fn (parser &TaggedLineParser[T]) is_tag_prefix[T](slug &string) bool {
	trimmed := slug.trim_right(stream_whitespace)
	for i in 0 .. parser.specs.len {
		if parser.specs[i].open.starts_with(trimmed) || parser.specs[i].close.starts_with(trimmed) {
			return true
		}
	}
	return false
}

fn (parser &TaggedLineParser[T]) match_open[T](slug &string) ?T {
	for i in 0 .. parser.specs.len {
		if parser.specs[i].open == *slug { return parser.specs[i].tag }
	}
	return none
}

fn (parser &TaggedLineParser[T]) match_close[T](slug &string) ?T {
	for i in 0 .. parser.specs.len {
		if parser.specs[i].close == *slug { return parser.specs[i].tag }
	}
	return none
}

fn push_segment[T](mut segments []TaggedLineSegment[T], segment TaggedLineSegment[T]) {
	match segment.kind {
		.normal {
			if segment.text.len == 0 { return }
			if segments.len > 0 && segments[segments.len - 1].kind == .normal {
				segments[segments.len - 1].text += segment.text
				return
			}
			segments << segment
		}
		.tag_delta {
			if segment.text.len == 0 { return }
			if segments.len > 0 && segments[segments.len - 1].kind == .tag_delta && segments[segments.len - 1].tag == segment.tag {
				segments[segments.len - 1].text += segment.text
				return
			}
			segments << segment
		}
		.tag_start, .tag_end { segments << segment }
	}
}
