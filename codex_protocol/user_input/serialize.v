module user_input

import codex_protocol.models
import encoding.utf8
import serde_json
import std_path

// Explicit serde derives preserve declaration order, snake_case variant names,
// the internally tagged representation, and the two omitted image Options.
pub fn (input &UserInput) serialize_json() !string {
	value := &input.variant
	match value {
		UserInputText {
			mut elements := []string{cap: value.text_elements.len}
			for index in 0 .. value.text_elements.len {
				elements << value.text_elements[index].serialize_json()!
			}
			return '{"type":"text","text":${serde_json.quote_string(&value.text)},"text_elements":[' + elements.join(',') + ']}'
		}
		UserInputImage {
			mut encoded := '{"type":"image","image_url":${serde_json.quote_string(&value.image_url)}'
			if detail := value.detail { encoded += ',"detail":${detail.serialize_json()!}' }
			return encoded + '}'
		}
		UserInputLocalImage {
			mut encoded := '{"type":"local_image","path":${value.path.serialize_json()!}'
			if detail := value.detail { encoded += ',"detail":${detail.serialize_json()!}' }
			return encoded + '}'
		}
		UserInputAudio {
			return '{"type":"audio","audio_url":${serde_json.quote_string(&value.audio_url)}}'
		}
		UserInputLocalAudio {
			return '{"type":"local_audio","path":${value.path.serialize_json()!}}'
		}
		UserInputSkill {
			return '{"type":"skill","name":${serde_json.quote_string(&value.name)},"path":${value.path.serialize_json()!}}'
		}
		UserInputMention {
			return '{"type":"mention","name":${serde_json.quote_string(&value.name)},"path":${serde_json.quote_string(&value.path)}}'
		}
	}
}

pub fn (element &TextElement) serialize_json() !string {
	mut placeholder := 'null'
	if value := element.placeholder { placeholder = serde_json.quote_string(&value) }
	return '{"byte_range":${element.byte_range.serialize_json()!},"placeholder":${placeholder}}'
}

pub fn (range ByteRange) serialize_json() !string {
	return '{"start":${range.start},"end":${range.end}}'
}

// V's custom JSON hook also retains these representations when nested. That
// hook is infallible; callers needing native-path encoding errors use the
// Result-returning serialize_json method above.
pub fn (input &UserInput) to_json() string {
	return input.serialize_json() or { panic(err) }
}

pub fn (element &TextElement) to_json() string {
	return element.serialize_json() or { panic(err) }
}

pub fn (range ByteRange) to_json() string {
	return range.serialize_json() or { panic(err) }
}

// serde_derive 1.0.228's generated __Field enum for the variant identifier.
enum UserInputKind {
	text
	image
	local_image
	audio
	local_audio
	skill
	mention
}

// Source: serde_derive/de/enum_internally.rs and serde/private/de.rs's
// TaggedContentVisitor. It first buffers every non-tag value as Content,
// preserving duplicate keys, then runs the selected variant's field visitor.
// The existing raw adapter prevalidates complete JSON syntax; exact malformed
// input error order and source-position diagnostics remain that shared boundary.
pub fn UserInput.deserialize_json(text &string) !UserInput {
	validate_input_utf8(text)!
	value := serde_json.raw_json_value(text)!
	is_sequence := value.text.starts_with('[')
	if !is_sequence && !value.text.starts_with('{') {
		return error('invalid type: ${value.unexpected()}, expected internally tagged enum UserInput')
	}
	fields := if is_sequence { []serde_json.RawJsonField{} } else { value.object_fields()! }
	sequence := if is_sequence { value.sequence_values()! } else { []serde_json.RawJsonValue{} }
	mut kind := UserInputKind.text
	mut tag_seen := false
	if is_sequence {
		if sequence.len == 0 { return error('missing field `type`') }
		kind = deserialize_kind(&sequence[0])!
		for index in 1 .. sequence.len {
			_ = serde_json.deserialize_content_at_depth(&sequence[index].text, 1)!
		}
	} else {
		for index in 0 .. fields.len {
			field := &fields[index]
			if field.name == 'type' {
				if tag_seen { return error('duplicate field `type`') }
				kind = deserialize_kind(&field.value)!
				tag_seen = true
			} else {
				_ = serde_json.deserialize_content_at_depth(&field.value.text, 1)!
			}
		}
		if !tag_seen { return error('missing field `type`') }
	}
	primary_name := match kind {
		.text { 'text' }
		.image { 'image_url' }
		.local_image, .local_audio { 'path' }
		.audio { 'audio_url' }
		.skill, .mention { 'name' }
	}
	mut primary := ''
	mut primary_seen := false
	mut path := ''
	mut path_seen := false
	mut elements := []TextElement{}
	mut elements_seen := false
	mut detail := ?models.ImageDetail(none)
	mut detail_seen := false
	if is_sequence {
		variant := match kind {
			.text { 'Text' }
			.image { 'Image' }
			.local_image { 'LocalImage' }
			.audio { 'Audio' }
			.local_audio { 'LocalAudio' }
			.skill { 'Skill' }
			.mention { 'Mention' }
		}
		field_count := if kind in [.audio, .local_audio] { 1 } else { 2 }
		count_text := if field_count == 1 { '1 element' } else { '2 elements' }
		if sequence.len < 2 {
			return error('invalid length 0, expected struct variant UserInput::${variant} with ${count_text}')
		}
		primary = if kind in [.local_image, .local_audio] {
			deserialize_path_string(&sequence[1])!
		} else {
			sequence[1].string_owned()!
		}
		primary_seen = true
		match kind {
			.text {
				if sequence.len >= 3 { elements = deserialize_elements(&sequence[2])! }
			}
			.image, .local_image {
				if sequence.len >= 3 && sequence[2].text != 'null' {
					detail = models.ImageDetail.deserialize_json(&sequence[2].text)!
				}
			}
			.skill, .mention {
				if sequence.len < 3 {
					return error('invalid length 1, expected struct variant UserInput::${variant} with 2 elements')
				}
				path = if kind == .skill {
					deserialize_path_string(&sequence[2])!
				} else {
					sequence[2].string_owned()!
				}
				path_seen = true
			}
			.audio, .local_audio {}
		}
		if sequence.len > field_count + 1 {
			return error('invalid length ${sequence.len - 1}, expected ${count_text} in sequence')
		}
	} else {
		for index in 0 .. fields.len {
			field := &fields[index]
			if field.name == primary_name {
				if primary_seen { return error('duplicate field `${primary_name}`') }
				primary = if kind in [.local_image, .local_audio] {
					deserialize_path_string(&field.value)!
				} else {
					field.value.string_owned()!
				}
				primary_seen = true
			} else if kind == .text && field.name == 'text_elements' {
				if elements_seen { return error('duplicate field `text_elements`') }
				elements = deserialize_elements(&field.value)!
				elements_seen = true
			} else if kind in [.image, .local_image] && field.name == 'detail' {
				if detail_seen { return error('duplicate field `detail`') }
				if field.value.text != 'null' {
					detail = models.ImageDetail.deserialize_json(&field.value.text)!
				}
				detail_seen = true
			} else if kind in [.skill, .mention] && field.name == 'path' {
				if path_seen { return error('duplicate field `path`') }
				path = if kind == .skill {
					deserialize_path_string(&field.value)!
				} else {
					field.value.string_owned()!
				}
				path_seen = true
			}
		}
	}
	if !primary_seen { return error('missing field `${primary_name}`') }
	if kind in [.skill, .mention] && !path_seen { return error('missing field `path`') }
	return UserInput.from_variant(match kind {
		.text { UserInputText{ text: primary, text_elements: elements } }
		.image { UserInputImage{ image_url: primary, detail: detail } }
		.local_image { UserInputLocalImage{ path: std_path.PathBuf.from(primary), detail: detail } }
		.audio { UserInputAudio{ audio_url: primary } }
		.local_audio { UserInputLocalAudio{ path: std_path.PathBuf.from(primary) } }
		.skill { UserInputSkill{ name: primary, path: std_path.PathBuf.from(path) } }
		.mention { UserInputMention{ name: primary, path: path } }
	})
}

fn deserialize_kind(value &serde_json.RawJsonValue) !UserInputKind {
	if !value.text.starts_with('"') {
		return error('invalid type: ${value.unexpected()}, expected variant identifier')
	}
	name := value.string_owned()!
	return match name {
		'text' { UserInputKind.text }
		'image' { UserInputKind.image }
		'local_image' { UserInputKind.local_image }
		'audio' { UserInputKind.audio }
		'local_audio' { UserInputKind.local_audio }
		'skill' { UserInputKind.skill }
		'mention' { UserInputKind.mention }
		else {
			return error('unknown variant `${name}`, expected one of `text`, `image`, `local_image`, `audio`, `local_audio`, `skill`, `mention`')
		}
	}
}

// serde::PathBufVisitor::visit_string consumes its String into PathBuf. A
// distinct expected type preserves the source's path-string diagnostics.
fn deserialize_path_string(value &serde_json.RawJsonValue) !string {
	if !value.text.starts_with('"') {
		return error('invalid type: ${value.unexpected()}, expected path string')
	}
	return value.string_owned()!
}

fn deserialize_elements(value &serde_json.RawJsonValue) ![]TextElement {
	values := value.sequence_values()!
	mut elements := []TextElement{cap: values.len}
	for index in 0 .. values.len {
		elements << deserialize_text_element(&values[index].text, true)!
	}
	return elements
}

pub fn TextElement.deserialize_json(text &string) !TextElement {
	validate_input_utf8(text)!
	return deserialize_text_element(text, false)
}

// serde_derive/de/struct_.rs visits known fields in order, rejects duplicates,
// and consumes unknown fields as IgnoredAny. Missing map Options become None;
// missing sequence Options require #[serde(default)], which placeholder lacks.
fn deserialize_text_element(text &string, buffered bool) !TextElement {
	value := serde_json.raw_json_value(text)!
	if value.text.starts_with('[') {
		sequence := value.sequence_values()!
		if sequence.len == 0 {
			return error('invalid length 0, expected struct TextElement with 2 elements')
		}
		range := deserialize_byte_range(&sequence[0].text, buffered)!
		if sequence.len == 1 {
			return error('invalid length 1, expected struct TextElement with 2 elements')
		}
		mut placeholder := ?string(none)
		if sequence[1].text != 'null' { placeholder = sequence[1].string_owned()! }
		if sequence.len > 2 {
			if buffered {
				return error('invalid length ${sequence.len}, expected 2 elements in sequence')
			}
			return error('trailing characters')
		}
		return TextElement.new(range, placeholder)
	}
	if !value.text.starts_with('{') {
		return error('invalid type: ${value.unexpected()}, expected struct TextElement')
	}
	fields := value.object_fields()!
	mut range := ByteRange{}
	mut range_seen := false
	mut placeholder := ''
	mut placeholder_present := false
	mut placeholder_seen := false
	for index in 0 .. fields.len {
		field := &fields[index]
		match field.name {
			'byte_range' {
				if range_seen { return error('duplicate field `byte_range`') }
				range = deserialize_byte_range(&field.value.text, buffered)!
				range_seen = true
			}
			'placeholder' {
				if placeholder_seen { return error('duplicate field `placeholder`') }
				if field.value.text != 'null' {
					placeholder = field.value.string_owned()!
					placeholder_present = true
				}
				placeholder_seen = true
			}
			else {}
		}
	}
	if !range_seen { return error('missing field `byte_range`') }
	if placeholder_present { return TextElement.new(range, placeholder) }
	return TextElement.new(range, none)
}

pub fn ByteRange.deserialize_json(text &string) !ByteRange {
	validate_input_utf8(text)!
	return deserialize_byte_range(text, false)
}

// The source JSON entry accepts Rust &str, which already guarantees UTF-8.
// V strings can hold arbitrary bytes; validate that invariant before entering
// the shared parser, including bytes inside fields that a visitor will ignore.
// This is serde_json's InvalidUnicodeCodePoint diagnostic at the input boundary.
fn validate_input_utf8(text &string) ! {
	if !utf8.validate(text.str, text.len) { return error('invalid unicode code point') }
}

fn deserialize_byte_range(text &string, buffered bool) !ByteRange {
	value := serde_json.raw_json_value(text)!
	if value.text.starts_with('[') {
		sequence := value.sequence_values()!
		if sequence.len == 0 {
			return error('invalid length 0, expected struct ByteRange with 2 elements')
		}
		start := deserialize_usize(&sequence[0], buffered)!
		if sequence.len == 1 {
			return error('invalid length 1, expected struct ByteRange with 2 elements')
		}
		end := deserialize_usize(&sequence[1], buffered)!
		if sequence.len > 2 {
			if buffered {
				return error('invalid length ${sequence.len}, expected 2 elements in sequence')
			}
			return error('trailing characters')
		}
		return ByteRange{ start: start, end: end }
	}
	if !value.text.starts_with('{') {
		return error('invalid type: ${value.unexpected()}, expected struct ByteRange')
	}
	fields := value.object_fields()!
	mut start := uint(0)
	mut end := uint(0)
	mut start_seen := false
	mut end_seen := false
	for index in 0 .. fields.len {
		field := &fields[index]
		match field.name {
			'start' {
				if start_seen { return error('duplicate field `start`') }
				start = deserialize_usize(&field.value, buffered)!
				start_seen = true
			}
			'end' {
				if end_seen { return error('duplicate field `end`') }
				end = deserialize_usize(&field.value, buffered)!
				end_seen = true
			}
			else {}
		}
	}
	if !start_seen { return error('missing field `start`') }
	if !end_seen { return error('missing field `end`') }
	return ByteRange{ start: start, end: end }
}

// serde::impl_deserialize_num!(usize) retains the target's unsigned pointer
// width. A direct typed JSON visitor uses deserialize_u64 even when the crate
// enables arbitrary_precision. Internally tagged UserInput first buffers
// Content: bounded integers stay signed/unsigned (including signed -0 = 0),
// while decimal, exponent and wider integer tokens arrive as Number maps.
fn deserialize_usize(value &serde_json.RawJsonValue, buffered bool) !uint {
	mut integer := u64(0)
	if buffered {
		content := serde_json.deserialize_content_number(&value.text)!
		match content.kind {
			.signed {
				if content.signed_value < 0 {
					return error('invalid value: integer `${content.signed_value}`, expected usize')
				}
				integer = u64(content.signed_value)
			}
			.unsigned { integer = content.unsigned_value }
			.map { return error('invalid type: map, expected usize') }
			.not_number { return error('invalid type: ${value.unexpected()}, expected usize') }
		}
	} else {
		expected := 'usize'
		integer = serde_json.deserialize_u64_named(&value.text, &expected)!
	}
	if integer > u64(~uint(0)) {
		return error('invalid value: integer `${integer}`, expected usize')
	}
	return uint(integer)
}
