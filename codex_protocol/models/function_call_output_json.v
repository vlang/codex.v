module models

import serde_json

// Explicit equivalents of models.rs's serde derives. V does not generate the
// source's internally tagged variants, omitted optional image detail, or untagged body.
pub fn (detail ImageDetail) serialize_json() !string {
	name := detail.str()
	return serde_json.quote_string(&name)
}

pub fn ImageDetail.deserialize_json(text &string) !ImageDetail {
	value := serde_json.raw_json_value(text)!
	mut name := ''
	if value.text.starts_with('"') {
		name = value.string_owned()!
	} else {
		// Serde unit variants also accept a single null-valued map entry.
		fields := value.object_fields()!
		if fields.len != 1 { return error('expected map with a single key') }
		if fields[0].value.text != 'null' { return error('expected unit') }
		name = fields[0].name.clone()
	}
	return match name {
		'auto' { ImageDetail.auto }
		'low' { ImageDetail.low }
		'high' { ImageDetail.high }
		'original' { ImageDetail.original }
		else {
			return error('unknown variant `${name}`, expected `auto`, `low`, `high` or `original`')
		}
	}
}

pub fn (item &FunctionCallOutputContentItem) serialize_json() !string {
	match item.kind {
		.input_text {
			return '{"type":"input_text","text":${serde_json.quote_string(&item.text)}}'
		}
		.input_image {
			mut encoded := '{"type":"input_image","image_url":${serde_json.quote_string(&item.image_url)}'
			if detail := item.detail { encoded += ',"detail":${detail.serialize_json()!}' }
			return encoded + '}'
		}
		.input_audio {
			return '{"type":"input_audio","audio_url":${serde_json.quote_string(&item.audio_url)}}'
		}
		.encrypted_content {
			return '{"type":"encrypted_content","encrypted_content":${serde_json.quote_string(&item.encrypted_content)}}'
		}
	}
}

enum FunctionOutputDeserializer {
	json
	buffered_content
}

pub fn FunctionCallOutputContentItem.deserialize_json(text &string) !FunctionCallOutputContentItem {
	return deserialize_function_output_item(text, .json)
}

// Source mapping: serde 1.0.228 enum_internally::deserialize and
// TaggedContentVisitor::{visit_map,visit_seq}. Raw fields retain Content::Map's
// duplicate keys, including nested enum maps. The source's variant field visitor
// runs only after the tag and all remaining Content have been read.
fn deserialize_function_output_item(text &string, source FunctionOutputDeserializer) !FunctionCallOutputContentItem {
	value := serde_json.raw_json_value(text)!
	is_sequence := value.text.starts_with('[')
	fields := if is_sequence { []serde_json.RawJsonField{} } else { value.object_fields()! }
	sequence := if is_sequence { value.sequence_values()! } else { []serde_json.RawJsonValue{} }
	mut kind := FunctionCallOutputContentItemKind.input_text
	mut tag_seen := false
	if is_sequence {
		if sequence.len == 0 { return error('missing field `type`') }
		kind = deserialize_function_output_kind(&sequence[0], source)!
		for index in 1 .. sequence.len {
			// ContentVisitor parses unknown and known payloads alike.
			_ = serde_json.deserialize_content_at_depth(&sequence[index].text, 1)!
		}
	} else {
		for index in 0 .. fields.len {
			field := &fields[index]
			if field.name == 'type' {
				if tag_seen { return error('duplicate field `type`') }
				kind = deserialize_function_output_kind(&field.value, source)!
				tag_seen = true
			} else {
				// ContentVisitor preserves arbitrary-precision numbers as private
				// maps. Keep raw fields for the later duplicate-preserving visit.
				_ = serde_json.deserialize_content_at_depth(&field.value.text, 1)!
			}
		}
		if !tag_seen { return error('missing field `type`') }
	}
	payload_name := match kind {
		.input_text { 'text' }
		.input_image { 'image_url' }
		.input_audio { 'audio_url' }
		.encrypted_content { 'encrypted_content' }
	}
	mut payload := ''
	mut payload_seen := false
	mut detail := ?ImageDetail(none)
	mut detail_seen := false
	if is_sequence {
		maximum := if kind == .input_image { 3 } else { 2 }
		if sequence.len < 2 || sequence.len > maximum {
			return error('invalid FunctionCallOutputContentItem sequence length')
		}
		payload = function_output_content_string(&sequence[1])!
		payload_seen = true
		if kind == .input_image && sequence.len == 3 && sequence[2].text != 'null' {
			detail = ImageDetail.deserialize_json(&sequence[2].text)!
		}
	} else {
		for index in 0 .. fields.len {
			field := &fields[index]
			if field.name == payload_name {
				if payload_seen { return error('duplicate field `${payload_name}`') }
				payload_seen = true
				payload = function_output_content_string(&field.value)!
			} else if kind == .input_image && field.name == 'detail' {
				if detail_seen { return error('duplicate field `detail`') }
				detail_seen = true
				if field.value.text != 'null' {
					detail = ImageDetail.deserialize_json(&field.value.text)!
				}
			}
		}
	}
	if !payload_seen { return error('missing field `${payload_name}`') }
	return match kind {
		.input_text { FunctionCallOutputContentItem{ kind: kind, text: payload } }
		.input_image {
			FunctionCallOutputContentItem{ kind: kind, image_url: payload, detail: detail }
		}
		.input_audio { FunctionCallOutputContentItem{ kind: kind, audio_url: payload } }
		.encrypted_content {
			FunctionCallOutputContentItem{ kind: kind, encrypted_content: payload }
		}
	}
}

// ContentDeserializer::deserialize_string accepts the buffered string variants
// and reports Content's numeric variant for other inputs. The raw field retains
// its original sign, which Value's arbitrary-precision representation loses on
// integer -0. Decimal/exponent and oversized integer tokens are Content::Map.
fn function_output_content_string(value &serde_json.RawJsonValue) !string {
	if value.text.starts_with('"') { return value.string_owned()! }
	number := serde_json.deserialize_content_number(&value.text)!
	unexpected := match number.kind {
		.signed { 'integer `${number.signed_value}`' }
		.unsigned { 'integer `${number.unsigned_value}`' }
		.map { 'map' }
		.not_number { value.unexpected() }
	}
	return error('invalid type: ${unexpected}, expected a string')
}

// serde_derive's identifier visitor maps strings and unsigned variant indices.
// serde_json::Deserializer supplies strings for direct identifiers; the outer
// untagged body supplies ContentRefDeserializer, which also supplies u64 indices.
fn deserialize_function_output_kind(value &serde_json.RawJsonValue, source FunctionOutputDeserializer) !FunctionCallOutputContentItemKind {
	if source == .buffered_content && !value.text.starts_with('"') {
		// ContentRefDeserializer::deserialize_identifier accepts U64, but not
		// I64 (including -0), nor NumberDeserializer's arbitrary-precision Map.
		number := serde_json.deserialize_content_number(&value.text)!
		index := match number.kind {
			.unsigned { number.unsigned_value }
			.signed {
				return error('invalid type: integer `${number.signed_value}`, expected variant identifier')
			}
			.map { return error('invalid type: map, expected variant identifier') }
			.not_number {
				return error('invalid type: ${value.unexpected()}, expected variant identifier')
			}
		}
		return match index {
			0 { FunctionCallOutputContentItemKind.input_text }
			1 { FunctionCallOutputContentItemKind.input_image }
			2 { FunctionCallOutputContentItemKind.input_audio }
			3 { FunctionCallOutputContentItemKind.encrypted_content }
			else {
				return error('invalid value: integer `${index}`, expected variant index 0 <= i < 4')
			}
		}
	}
	name := value.string_owned()!
	return match name {
		'input_text' { FunctionCallOutputContentItemKind.input_text }
		'input_image' { FunctionCallOutputContentItemKind.input_image }
		'input_audio' { FunctionCallOutputContentItemKind.input_audio }
		'encrypted_content' { FunctionCallOutputContentItemKind.encrypted_content }
		else { return error('unknown variant `${name}` for FunctionCallOutputContentItem') }
	}
}

pub fn (body &FunctionCallOutputBody) serialize_json() !string {
	match body.kind {
		.text { return serde_json.quote_string(&body.text) }
		.content_items {
			mut encoded := []string{cap: body.content_items.len}
			for index in 0 .. body.content_items.len {
				encoded << body.content_items[index].serialize_json()!
			}
			return '[' + encoded.join(',') + ']'
		}
	}
}

pub fn FunctionCallOutputBody.deserialize_json(text &string) !FunctionCallOutputBody {
	// enum_untagged::deserialize first buffers the entire JSON Content. Validate
	// through ContentVisitor, which keeps private Number/RawValue-looking maps
	// as ordinary maps. Retain raw lexemes for duplicate-preserving later visits.
	_ = serde_json.deserialize_content_at_depth(text, 0)!
	value := serde_json.raw_json_value(text)!
	// Serde's untagged enum attempts Text first and ContentItems second,
	// reporting the enum-level error when neither variant can deserialize.
	if value.text.starts_with('"') {
		content := value.string_owned()!
		return FunctionCallOutputBody{ kind: .text, text: content }
	}
	values := value.sequence_values() or {
		return error('data did not match any variant of untagged enum FunctionCallOutputBody')
	}
	mut items := []FunctionCallOutputContentItem{cap: values.len}
	for index in 0 .. values.len {
		item := deserialize_function_output_item(&values[index].text, .buffered_content) or {
			return error('data did not match any variant of untagged enum FunctionCallOutputBody')
		}
		items << item
	}
	return FunctionCallOutputBody{ kind: .content_items, content_items: items }
}

// `function_call_output.output` is encoded as either:
//   - an array of structured content items
//   - a plain string
pub fn (output &FunctionCallOutputPayload) serialize_json() !string {
	return output.body.serialize_json()!
}

pub fn FunctionCallOutputPayload.deserialize_json(text &string) !FunctionCallOutputPayload {
	body := FunctionCallOutputBody.deserialize_json(text)!
	return FunctionCallOutputPayload{ body: body, success: none }
}

// Implement Display so callers can treat the payload like a plain string when logging or doing
// trivial substring checks in tests (existing tests call `.contains()` on the output). For
// `ContentItems`, Display emits a JSON representation.
pub fn (output &FunctionCallOutputPayload) str() string {
	return match output.body.kind {
		.text { output.body.text.clone() }
		.content_items { output.body.serialize_json() or { '' } }
	}
}
