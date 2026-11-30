module realtime

import encoding.utf8
import serde_json

// Explicit serde_derive 1.0.228 expansions preserve source field order, enum
// tags, and the flattened content. The V hook uses the same wire representation
// when these values occur inside an enclosing translated protocol type.
pub fn (item &RealtimeItem) serialize_json() !string {
	content := item.content.serialize_json()!
	return '{"id":${serde_json.quote_string(&item.id)},"realtime_session_id":${serde_json.quote_string(&item.realtime_session_id)},' + content[1..]
}

pub fn (content &RealtimeItemContent) serialize_json() !string {
	value := &content.variant
	return match value {
		RealtimeSessionStarted { '{"type":"realtime_session_started"}' }
		TranscriptSegment {
			'{"type":"transcript_segment","role":${value.role.serialize_json()!},"text":${serde_json.quote_string(&value.text)}}'
		}
		BemItemPromoted {
			'{"type":"bem_item_promoted","turn_id":${serde_json.quote_string(&value.turn_id)},"item_id":${serde_json.quote_string(&value.item_id)},"presentation":${value.presentation.serialize_json()!}}'
		}
		RealtimeSessionClosed {
			'{"type":"realtime_session_closed","outcome":${value.outcome.serialize_json()!}}'
		}
	}
}

pub fn (outcome RealtimeSessionOutcome) serialize_json() !string {
	return match outcome {
		.ended { '"ended"' }
		.failed { '"failed"' }
	}
}

pub fn (role RealtimeTranscriptRole) serialize_json() !string {
	return match role {
		.user { '"user"' }
		.assistant { '"assistant"' }
	}
}

pub fn (presentation &BemItemPresentation) serialize_json() !string {
	value := &presentation.variant
	return match value {
		WholeItem { '{"type":"whole_item"}' }
		InlineMarkdown { '{"type":"inline_markdown"}' }
		InlineVisualization { '{"type":"inline_visualization","index":${value.index}}' }
	}
}

pub fn (item &RealtimeItem) to_json() string { return item.serialize_json() or { panic(err) } }

pub fn (content &RealtimeItemContent) to_json() string {
	return content.serialize_json() or { panic(err) }
}

pub fn (outcome RealtimeSessionOutcome) to_json() string {
	return outcome.serialize_json() or { panic(err) }
}

pub fn (role RealtimeTranscriptRole) to_json() string {
	return role.serialize_json() or { panic(err) }
}

pub fn (presentation &BemItemPresentation) to_json() string {
	return presentation.serialize_json() or { panic(err) }
}

// A flattened struct has only a map visitor. Named fields are decoded while
// walking the map; other fields are buffered as Serde Content before the
// required named fields and flattened enum are extracted, in that order.
// The existing raw adapter validates complete JSON syntax before visitors, so
// malformed-input error precedence and source positions remain its boundary.
pub fn RealtimeItem.deserialize_json(text &string) !RealtimeItem {
	value := serde_json.raw_json_value(text)!
	if !value.text.starts_with('{') {
		return error('invalid type: ${value.unexpected()}, expected struct RealtimeItem')
	}
	fields := value.object_fields()!
	mut id := ''
	mut id_seen := false
	mut session_id := ''
	mut session_seen := false
	for index in 0 .. fields.len {
		field := &fields[index]
		validate_utf8(&field.name)!
		match field.name {
			'id' {
				if id_seen { return error('duplicate field `id`') }
				id = deserialize_string(&field.value)!
				id_seen = true
			}
			'realtime_session_id' {
				if session_seen { return error('duplicate field `realtime_session_id`') }
				session_id = deserialize_string(&field.value)!
				session_seen = true
			}
			else { validate_content(&field.value)! }
		}
	}
	if !id_seen { return error('missing field `id`') }
	if !session_seen { return error('missing field `realtime_session_id`') }
	// The named fields can remain in this borrowed view: the flattened enum
	// ignores them, while used fields retain original order and duplicates.
	sequence := []serde_json.RawJsonValue{}
	content := deserialize_content_fields(&fields, &sequence, false, true)!
	return RealtimeItem{ id: id, realtime_session_id: session_id, content: content }
}

enum ContentKind {
	realtime_session_started
	transcript_segment
	bem_item_promoted
	realtime_session_closed
}

pub fn RealtimeItemContent.deserialize_json(text &string) !RealtimeItemContent {
	value := serde_json.raw_json_value(text)!
	is_sequence := value.text.starts_with('[')
	if !is_sequence && !value.text.starts_with('{') {
		return error('invalid type: ${value.unexpected()}, expected internally tagged enum RealtimeItemContent')
	}
	fields := if is_sequence { []serde_json.RawJsonField{} } else { value.object_fields()! }
	sequence := if is_sequence { value.sequence_values()! } else { []serde_json.RawJsonValue{} }
	return deserialize_content_fields(&fields, &sequence, is_sequence, false)
}

// TaggedContentVisitor reads the tag and buffers each non-tag value. The
// selected variant then visits that ordered map/sequence, preserving duplicate
// rejection and source field order for missing-field checks.
fn deserialize_content_fields(fields &[]serde_json.RawJsonField, sequence &[]serde_json.RawJsonValue, is_sequence bool, buffered bool) !RealtimeItemContent {
	mut kind := ContentKind.realtime_session_started
	mut tag_seen := false
	if is_sequence {
		if sequence.len == 0 { return error('missing field `type`') }
		kind = deserialize_content_kind(&(*sequence)[0], buffered)!
		for index in 1 .. sequence.len { validate_content(&(*sequence)[index])! }
	} else {
		for index in 0 .. fields.len {
			field := &(*fields)[index]
			validate_utf8(&field.name)!
			if field.name == 'type' {
				if tag_seen { return error('duplicate field `type`') }
				kind = deserialize_content_kind(&field.value, buffered)!
				tag_seen = true
			} else if !buffered {
				validate_content(&field.value)!
			}
		}
		if !tag_seen { return error('missing field `type`') }
	}
	if kind == .realtime_session_started {
		if is_sequence && sequence.len > 1 {
			return error('invalid length ${sequence.len - 1}, expected 0 elements in sequence')
		}
		return RealtimeItemContent.from_variant(RealtimeSessionStarted{})
	}
	mut role := RealtimeTranscriptRole.user
	mut role_seen := false
	mut text := ''
	mut text_seen := false
	mut turn_id := ''
	mut turn_seen := false
	mut item_id := ''
	mut item_seen := false
	mut presentation := BemItemPresentation.from_variant(WholeItem{})
	mut presentation_seen := false
	mut outcome := RealtimeSessionOutcome.ended
	mut outcome_seen := false
	if is_sequence {
		match kind {
			.transcript_segment {
				if sequence.len < 2 {
					return error('invalid length 0, expected struct variant RealtimeItemContent::TranscriptSegment with 2 elements')
				}
				role = deserialize_role(&(*sequence)[1], true)!
				if sequence.len < 3 {
					return error('invalid length 1, expected struct variant RealtimeItemContent::TranscriptSegment with 2 elements')
				}
				text = deserialize_string(&(*sequence)[2])!
				if sequence.len > 3 {
					return error('invalid length ${sequence.len - 1}, expected 2 elements in sequence')
				}
			}
			.bem_item_promoted {
				if sequence.len < 2 {
					return error('invalid length 0, expected struct variant RealtimeItemContent::BemItemPromoted with 3 elements')
				}
				turn_id = deserialize_string(&(*sequence)[1])!
				if sequence.len < 3 {
					return error('invalid length 1, expected struct variant RealtimeItemContent::BemItemPromoted with 3 elements')
				}
				item_id = deserialize_string(&(*sequence)[2])!
				if sequence.len < 4 {
					return error('invalid length 2, expected struct variant RealtimeItemContent::BemItemPromoted with 3 elements')
				}
				presentation = deserialize_presentation(&(*sequence)[3], true)!
				if sequence.len > 4 {
					return error('invalid length ${sequence.len - 1}, expected 3 elements in sequence')
				}
			}
			.realtime_session_closed {
				if sequence.len < 2 {
					return error('invalid length 0, expected struct variant RealtimeItemContent::RealtimeSessionClosed with 1 element')
				}
				outcome = deserialize_outcome(&(*sequence)[1], true)!
				if sequence.len > 2 {
					return error('invalid length ${sequence.len - 1}, expected 1 element in sequence')
				}
			}
			.realtime_session_started {}
		}
	} else {
		for index in 0 .. fields.len {
			field := &(*fields)[index]
			if kind == .transcript_segment && field.name == 'role' {
				if role_seen { return error('duplicate field `role`') }
				role = deserialize_role(&field.value, true)!
				role_seen = true
			} else if kind == .transcript_segment && field.name == 'text' {
				if text_seen { return error('duplicate field `text`') }
				text = deserialize_string(&field.value)!
				text_seen = true
			} else if kind == .bem_item_promoted && field.name == 'turn_id' {
				if turn_seen { return error('duplicate field `turn_id`') }
				turn_id = deserialize_string(&field.value)!
				turn_seen = true
			} else if kind == .bem_item_promoted && field.name == 'item_id' {
				if item_seen { return error('duplicate field `item_id`') }
				item_id = deserialize_string(&field.value)!
				item_seen = true
			} else if kind == .bem_item_promoted && field.name == 'presentation' {
				if presentation_seen { return error('duplicate field `presentation`') }
				presentation = deserialize_presentation(&field.value, true)!
				presentation_seen = true
			} else if kind == .realtime_session_closed && field.name == 'outcome' {
				if outcome_seen { return error('duplicate field `outcome`') }
				outcome = deserialize_outcome(&field.value, true)!
				outcome_seen = true
			}
		}
		match kind {
			.transcript_segment {
				if !role_seen { return error('missing field `role`') }
				if !text_seen { return error('missing field `text`') }
			}
			.bem_item_promoted {
				if !turn_seen { return error('missing field `turn_id`') }
				if !item_seen { return error('missing field `item_id`') }
				if !presentation_seen { return error('missing field `presentation`') }
			}
			.realtime_session_closed {
				if !outcome_seen { return error('missing field `outcome`') }
			}
			.realtime_session_started {}
		}
	}
	return RealtimeItemContent.from_variant(match kind {
		.realtime_session_started { RealtimeSessionStarted{} }
		.transcript_segment { TranscriptSegment{ role: role, text: text } }
		.bem_item_promoted {
			BemItemPromoted{ turn_id: turn_id, item_id: item_id, presentation: presentation }
		}
		.realtime_session_closed { RealtimeSessionClosed{ outcome: outcome } }
	})
}

fn deserialize_content_kind(value &serde_json.RawJsonValue, buffered bool) !ContentKind {
	if buffered && !value.text.starts_with('"') {
		number := serde_json.deserialize_content_number(&value.text)!
		if number.kind == .signed {
			return error('invalid type: integer `${number.signed_value}`, expected variant identifier')
		}
		if number.kind == .map { return error('invalid type: map, expected variant identifier') }
		if number.kind == .unsigned {
			index := number.unsigned_value
			return match index {
				0 { ContentKind.realtime_session_started }
				1 { ContentKind.transcript_segment }
				2 { ContentKind.bem_item_promoted }
				3 { ContentKind.realtime_session_closed }
				else {
					return error('invalid value: integer `${index}`, expected variant index 0 <= i < 4')
				}
			}
		}
	}
	if !value.text.starts_with('"') {
		return error('invalid type: ${value.unexpected()}, expected variant identifier')
	}
	name := deserialize_string(value)!
	return match name {
		'realtime_session_started' { ContentKind.realtime_session_started }
		'transcript_segment' { ContentKind.transcript_segment }
		'bem_item_promoted' { ContentKind.bem_item_promoted }
		'realtime_session_closed' { ContentKind.realtime_session_closed }
		else {
			return error('unknown variant `${name}`, expected one of `realtime_session_started`, `transcript_segment`, `bem_item_promoted`, `realtime_session_closed`')
		}
	}
}

enum PresentationKind {
	whole_item
	inline_markdown
	inline_visualization
}

pub fn BemItemPresentation.deserialize_json(text &string) !BemItemPresentation {
	value := serde_json.raw_json_value(text)!
	return deserialize_presentation(&value, false)
}

fn deserialize_presentation(value &serde_json.RawJsonValue, buffered bool) !BemItemPresentation {
	is_sequence := value.text.starts_with('[')
	if !is_sequence && !value.text.starts_with('{') {
		return error('invalid type: ${value.unexpected()}, expected internally tagged enum BemItemPresentation')
	}
	fields := if is_sequence { []serde_json.RawJsonField{} } else { value.object_fields()! }
	sequence := if is_sequence { value.sequence_values()! } else { []serde_json.RawJsonValue{} }
	mut kind := PresentationKind.whole_item
	mut tag_seen := false
	if is_sequence {
		if sequence.len == 0 { return error('missing field `type`') }
		kind = deserialize_presentation_kind(&sequence[0], buffered)!
		for index in 1 .. sequence.len { validate_content(&sequence[index])! }
	} else {
		for index in 0 .. fields.len {
			field := &fields[index]
			validate_utf8(&field.name)!
			if field.name == 'type' {
				if tag_seen { return error('duplicate field `type`') }
				kind = deserialize_presentation_kind(&field.value, buffered)!
				tag_seen = true
			} else if !buffered {
				validate_content(&field.value)!
			}
		}
		if !tag_seen { return error('missing field `type`') }
	}
	if kind != .inline_visualization {
		if is_sequence && sequence.len > 1 {
			return error('invalid length ${sequence.len - 1}, expected 0 elements in sequence')
		}
		return BemItemPresentation.from_variant(if kind == .whole_item {
			BemItemPresentationVariant(WholeItem{})
		} else {
			InlineMarkdown{}
		})
	}
	mut index_value := u32(0)
	mut index_seen := false
	if is_sequence {
		if sequence.len < 2 {
			return error('invalid length 0, expected struct variant BemItemPresentation::InlineVisualization with 1 element')
		}
		index_value = deserialize_u32(&sequence[1])!
		if sequence.len > 2 {
			return error('invalid length ${sequence.len - 1}, expected 1 element in sequence')
		}
	} else {
		for index in 0 .. fields.len {
			field := &fields[index]
			if field.name == 'index' {
				if index_seen { return error('duplicate field `index`') }
				index_value = deserialize_u32(&field.value)!
				index_seen = true
			}
		}
		if !index_seen { return error('missing field `index`') }
	}
	return BemItemPresentation.from_variant(InlineVisualization{ index: index_value })
}

fn deserialize_presentation_kind(value &serde_json.RawJsonValue, buffered bool) !PresentationKind {
	if buffered && !value.text.starts_with('"') {
		number := serde_json.deserialize_content_number(&value.text)!
		if number.kind == .signed {
			return error('invalid type: integer `${number.signed_value}`, expected variant identifier')
		}
		if number.kind == .map { return error('invalid type: map, expected variant identifier') }
		if number.kind == .unsigned {
			index := number.unsigned_value
			return match index {
				0 { PresentationKind.whole_item }
				1 { PresentationKind.inline_markdown }
				2 { PresentationKind.inline_visualization }
				else {
					return error('invalid value: integer `${index}`, expected variant index 0 <= i < 3')
				}
			}
		}
	}
	if !value.text.starts_with('"') {
		return error('invalid type: ${value.unexpected()}, expected variant identifier')
	}
	name := deserialize_string(value)!
	return match name {
		'whole_item' { PresentationKind.whole_item }
		'inline_markdown' { PresentationKind.inline_markdown }
		'inline_visualization' { PresentationKind.inline_visualization }
		else {
			return error('unknown variant `${name}`, expected one of `whole_item`, `inline_markdown`, `inline_visualization`')
		}
	}
}

pub fn RealtimeSessionOutcome.deserialize_json(text &string) !RealtimeSessionOutcome {
	value := serde_json.raw_json_value(text)!
	return deserialize_outcome(&value, false)
}

pub fn RealtimeTranscriptRole.deserialize_json(text &string) !RealtimeTranscriptRole {
	value := serde_json.raw_json_value(text)!
	return deserialize_role(&value, false)
}

fn deserialize_outcome(value &serde_json.RawJsonValue, buffered bool) !RealtimeSessionOutcome {
	name := unit_variant_name(value, buffered)!
	outcome := match name {
		'ended' { RealtimeSessionOutcome.ended }
		'failed' { RealtimeSessionOutcome.failed }
		else { return error('unknown variant `${name}`, expected `ended` or `failed`') }
	}
	validate_unit_payload(value)!
	return outcome
}

fn deserialize_role(value &serde_json.RawJsonValue, buffered bool) !RealtimeTranscriptRole {
	name := unit_variant_name(value, buffered)!
	role := match name {
		'user' { RealtimeTranscriptRole.user }
		'assistant' { RealtimeTranscriptRole.assistant }
		else { return error('unknown variant `${name}`, expected `user` or `assistant`') }
	}
	validate_unit_payload(value)!
	return role
}

// JSON's direct externally tagged enum visitor and ContentDeserializer differ
// in when they reject an object with zero or multiple entries. Preserve that
// distinction for roles/outcomes nested in an internally tagged payload.
fn unit_variant_name(value &serde_json.RawJsonValue, buffered bool) !string {
	if value.text.starts_with('"') { return deserialize_string(value) }
	if !value.text.starts_with('{') {
		if buffered { return error('invalid type: ${value.unexpected()}, expected string or map') }
		return error('expected value')
	}
	fields := value.object_fields()!
	if buffered && fields.len != 1 {
		return error('invalid value: map, expected map with a single key')
	}
	if fields.len == 0 { return error('expected value') }
	validate_utf8(&fields[0].name)!
	return fields[0].name.clone()
}

fn validate_unit_payload(value &serde_json.RawJsonValue) ! {
	if !value.text.starts_with('{') { return }
	fields := value.object_fields()!
	if fields[0].value.text != 'null' {
		return error('invalid type: ${fields[0].value.unexpected()}, expected unit')
	}
	if fields.len != 1 { return error('expected value') }
}

// The tagged payload is decoded through ContentDeserializer. With the source
// workspace's arbitrary_precision feature, decimal/exponent/unbounded numbers
// arrive as the private Number map, while -0 arrives as signed integer zero.
fn deserialize_u32(value &serde_json.RawJsonValue) !u32 {
	number := serde_json.deserialize_content_number(&value.text)!
	integer := match number.kind {
		.unsigned { number.unsigned_value }
		.signed {
			if number.signed_value < 0 {
				return error('invalid value: integer `${number.signed_value}`, expected u32')
			}
			u64(number.signed_value)
		}
		.map { return error('invalid type: map, expected u32') }
		.not_number { return error('invalid type: ${value.unexpected()}, expected u32') }
	}
	if integer > u64(4294967295) {
		return error('invalid value: integer `${integer}`, expected u32')
	}
	return u32(integer)
}

fn deserialize_string(value &serde_json.RawJsonValue) !string {
	text := value.string_owned()!
	validate_utf8(&text)!
	return text
}

fn validate_content(value &serde_json.RawJsonValue) ! {
	// ContentVisitor reads each string through SliceRead, which validates
	// UTF-8 at its closing quote and retains that exact reader position.
	_ = serde_json.deserialize_content_at_depth(&value.text, 1)!
}

fn validate_utf8(value &string) ! {
	if !utf8.validate(value.str, value.len) { return error('invalid unicode code point') }
}
