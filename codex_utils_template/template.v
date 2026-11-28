// Minimal strict templating for prompt and text assets.
//
// Supported syntax:
// - `{{ name }}` placeholder interpolation
// - `{{{{` for a literal `{{`
// - `}}}}` for a literal `}}`
module codex_utils_template

import encoding.utf8

pub enum TemplateParseErrorKind {
	empty_placeholder
	nested_placeholder
	unmatched_closing_delimiter
	unterminated_placeholder
}

pub struct TemplateParseError {
pub:
	kind  TemplateParseErrorKind
	start u64
}

pub fn (err &TemplateParseError) msg() string {
	return match err.kind {
		.empty_placeholder { 'template placeholder at byte ${err.start} is empty' }
		.nested_placeholder {
			'template placeholder starting at byte ${err.start} contains a nested `{`'
		}
		.unmatched_closing_delimiter { 'template contains an unmatched `}` at byte ${err.start}' }
		.unterminated_placeholder {
			'template placeholder starting at byte ${err.start} is missing `}`'
		}
	}
}

pub fn (err &TemplateParseError) str() string {
	return err.msg()
}

pub fn (err &TemplateParseError) code() int {
	return 0
}

pub fn (err &TemplateParseError) clone() TemplateParseError {
	return TemplateParseError{ kind: err.kind, start: err.start }
}

pub fn (left &TemplateParseError) == (right &TemplateParseError) bool {
	return left.kind == right.kind && left.start == right.start
}

pub enum TemplateRenderErrorKind {
	duplicate_value
	extra_value
	missing_value
}

pub struct TemplateRenderError {
pub:
	kind TemplateRenderErrorKind
	name string
}

pub fn (err &TemplateRenderError) msg() string {
	return match err.kind {
		.duplicate_value { 'template value `${err.name}` was provided more than once' }
		.extra_value { 'template value `${err.name}` is not used by this template' }
		.missing_value { 'template placeholder `${err.name}` is missing a value' }
	}
}

pub fn (err &TemplateRenderError) str() string {
	return err.msg()
}

pub fn (err &TemplateRenderError) code() int {
	return 0
}

pub fn (err &TemplateRenderError) clone() TemplateRenderError {
	return TemplateRenderError{ kind: err.kind, name: err.name.clone() }
}

pub fn (left &TemplateRenderError) == (right &TemplateRenderError) bool {
	return left.kind == right.kind && left.name == right.name
}

pub type TemplateErrorSource = TemplateParseError | TemplateRenderError

pub struct TemplateError {
pub:
	cause TemplateErrorSource
}

pub fn (err &TemplateError) msg() string {
	return match err.cause {
		TemplateParseError { err.cause.msg() }
		TemplateRenderError { err.cause.msg() }
	}
}

pub fn (err &TemplateError) str() string {
	return err.msg()
}

pub fn (err &TemplateError) code() int {
	return 0
}

// Both source variants return Some(&error). The V result borrows that always
// present cause directly, without allocating an error or extending its lifetime.
pub fn (err &TemplateError) source() &TemplateErrorSource {
	return &err.cause
}

pub fn TemplateError.from_parse(value TemplateParseError) TemplateError {
	return TemplateError{ cause: value }
}

pub fn TemplateError.from_render(value TemplateRenderError) TemplateError {
	return TemplateError{ cause: value }
}

pub fn (err &TemplateError) clone() TemplateError {
	return match err.cause {
		TemplateParseError { TemplateError.from_parse(err.cause.clone()) }
		TemplateRenderError { TemplateError.from_render(err.cause.clone()) }
	}
}

pub fn (left &TemplateError) == (right &TemplateError) bool {
	match left.cause {
		TemplateParseError {
			return right.cause is TemplateParseError && left.cause == right.cause
		}
		TemplateRenderError {
			return right.cause is TemplateRenderError && left.cause == right.cause
		}
	}
}

enum SegmentKind {
	literal
	placeholder
}

struct Segment {
	kind SegmentKind
mut:
	text string
}

fn (segment &Segment) clone() Segment {
	return Segment{ kind: segment.kind, text: segment.text.clone() }
}

fn (left &Segment) == (right &Segment) bool {
	return left.kind == right.kind && left.text == right.text
}

pub struct Template {
	// V's map provides set membership; sorted keys preserve BTreeSet iteration.
	placeholder_names map[string]bool
	segments          []Segment
}

// V uses a named pair for Rust's (K, V) iterator items. The array is consumed,
// matching IntoIterator; build_variable_map owns each AsRef<str>().to_string().
pub struct TemplateVariable {
pub:
	name  string
	value string
}

pub fn Template.parse(source &string) !Template {
	mut placeholders := map[string]bool{}
	mut segments := []Segment{}
	mut literal_start := 0
	mut cursor := 0

	for cursor < source.len {
		rest := (*source)[cursor..]
		if rest.starts_with('{{{{') {
			literal := (*source)[literal_start..cursor]
			push_literal(mut segments, &literal)
			escaped := '{{'
			push_literal(mut segments, &escaped)
			cursor += '{{{{'.len
			literal_start = cursor
			continue
		}
		if rest.starts_with('}}}}') {
			literal := (*source)[literal_start..cursor]
			push_literal(mut segments, &literal)
			escaped := '}}'
			push_literal(mut segments, &escaped)
			cursor += '}}}}'.len
			literal_start = cursor
			continue
		}
		if rest.starts_with('{{') {
			literal := (*source)[literal_start..cursor]
			push_literal(mut segments, &literal)
			placeholder, next_cursor := parse_placeholder(source, cursor)!
			placeholders[placeholder.clone()] = true
			segments << Segment{ kind: .placeholder, text: placeholder }
			cursor = next_cursor
			literal_start = cursor
			continue
		}
		if rest.starts_with('}}') {
			return TemplateParseError{ kind: .unmatched_closing_delimiter, start: u64(cursor) }
		}

		_, width := utf8.decode_rune_at(*source, cursor)
		if width == 0 {
			break
		}
		cursor += width
	}

	literal := (*source)[literal_start..]
	push_literal(mut segments, &literal)
	return Template{ placeholder_names: placeholders, segments: segments }
}

// Rust returns an exact-size iterator of borrowed strings. V returns the sorted
// owned keys because it cannot express that iterator's borrowed string lifetime.
pub fn (template &Template) placeholders() []string {
	mut names := template.placeholder_names.keys()
	names.sort()
	return names
}

pub fn (template &Template) render(variables []TemplateVariable) !string {
	values := build_variable_map(variables)!

	for placeholder in template.placeholders() {
		if placeholder !in values {
			return TemplateRenderError{ kind: .missing_value, name: placeholder.clone() }
		}
	}

	mut names := values.keys()
	names.sort()
	for name in names {
		if name !in template.placeholder_names {
			return TemplateRenderError{ kind: .extra_value, name: name.clone() }
		}
	}

	mut rendered := ''
	for segment in template.segments {
		match segment.kind {
			.literal {
				rendered += segment.text
			}
			.placeholder {
				// Rust BTreeMap::get borrows the value. V requires unsafe for a
				// map value's address; values is immutable for this entire borrow.
				value := unsafe {
					&(values[segment.text] or {
						return TemplateRenderError{ kind: .missing_value, name: segment.text.clone() }
					})
				}
				rendered += *value
			}
		}
	}
	return rendered
}

pub fn (template &Template) clone() Template {
	mut segments := []Segment{cap: template.segments.len}
	for segment in template.segments {
		segments << segment.clone()
	}
	return Template{ placeholder_names: template.placeholder_names.clone(), segments: segments }
}

pub fn (left &Template) == (right &Template) bool {
	return left.placeholder_names == right.placeholder_names && left.segments == right.segments
}

pub fn render(template &string, variables []TemplateVariable) !string {
	parsed := Template.parse(template) or {
		return TemplateError.from_parse(err as TemplateParseError)
	}
	return parsed.render(variables) or {
		return TemplateError.from_render(err as TemplateRenderError)
	}
}

fn push_literal(mut segments []Segment, literal &string) {
	if literal.len == 0 {
		return
	}

	if segments.len > 0 && segments[segments.len - 1].kind == .literal {
		segments[segments.len - 1].text += *literal
	} else {
		segments << Segment{ kind: .literal, text: literal.clone() }
	}
}

// Rust str::trim uses Unicode White_Space. This is the same character set used
// by the existing string translations; V's trim_space only covers ASCII.
const unicode_whitespace = '\u0009\u000a\u000b\u000c\u000d\u0020\u0085\u00a0\u1680\u2000\u2001\u2002\u2003\u2004\u2005\u2006\u2007\u2008\u2009\u200a\u2028\u2029\u202f\u205f\u3000'

fn parse_placeholder(source &string, start int) !(string, int) {
	placeholder_start := start + '{{'.len
	mut cursor := placeholder_start

	for cursor < source.len {
		rest := (*source)[cursor..]
		if rest.starts_with('{{') {
			return TemplateParseError{ kind: .nested_placeholder, start: u64(start) }
		}
		if rest.starts_with('}}') {
			// V trim already owns the selected substring, fulfilling Rust's
			// trim().to_string() ownership boundary without a second copy.
			placeholder := (*source)[placeholder_start..cursor].trim(unicode_whitespace)
			if placeholder.len == 0 {
				return TemplateParseError{ kind: .empty_placeholder, start: u64(start) }
			}
			return placeholder, cursor + '}}'.len
		}

		_, width := utf8.decode_rune_at(*source, cursor)
		if width == 0 {
			break
		}
		cursor += width
	}

	return TemplateParseError{ kind: .unterminated_placeholder, start: u64(start) }
}

fn build_variable_map(variables []TemplateVariable) !map[string]string {
	mut values := map[string]string{}
	for variable in variables {
		name := variable.name.clone()
		previous := name in values
		values[name.clone()] = variable.value.clone()
		if previous {
			return TemplateRenderError{ kind: .duplicate_value, name: name }
		}
	}
	return values
}
