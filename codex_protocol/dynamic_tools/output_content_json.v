module dynamic_tools

import serde_json

// Direct equivalents of DynamicToolCallOutputContentItem's serde derive and
// camelCase wire attributes in protocol/src/dynamic_tools.rs.
pub fn (item &DynamicToolCallOutputContentItem) serialize_json() !string {
	return match item.kind {
		.input_text { '{"type":"inputText","text":${serde_json.quote_string(&item.text)}}' }
		.input_image {
			'{"type":"inputImage","imageUrl":${serde_json.quote_string(&item.image_url)}}'
		}
		.input_audio {
			'{"type":"inputAudio","audioUrl":${serde_json.quote_string(&item.audio_url)}}'
		}
	}
}

pub fn DynamicToolCallOutputContentItem.deserialize_json(text &string) !DynamicToolCallOutputContentItem {
	tag_name := 'type'
	tagged := serde_json.deserialize_tagged(text, &tag_name)!
	kind := match tagged.tag {
		'inputText' { DynamicToolCallOutputContentItemKind.input_text }
		'inputImage' { DynamicToolCallOutputContentItemKind.input_image }
		'inputAudio' { DynamicToolCallOutputContentItemKind.input_audio }
		else {
			return error('unknown variant `${tagged.tag}` for DynamicToolCallOutputContentItem')
		}
	}
	payload_name := match kind {
		.input_text { 'text' }
		.input_image { 'imageUrl' }
		.input_audio { 'audioUrl' }
	}
	mut payload := ''
	mut seen := false
	if tagged.input.is_sequence {
		if tagged.input.sequence.len != 1 {
			return error('invalid DynamicToolCallOutputContentItem sequence length')
		}
		payload = tagged.input.sequence[0].string_owned()!
		seen = true
	} else {
		for index in 0 .. tagged.input.fields.len {
			field := &tagged.input.fields[index]
			if field.name == payload_name {
				if seen { return error('duplicate field `${payload_name}`') }
				seen = true
				payload = field.value.string_owned()!
			}
		}
	}
	if !seen { return error('missing field `${payload_name}`') }
	return match kind {
		.input_text { DynamicToolCallOutputContentItem{ kind: kind, text: payload } }
		.input_image { DynamicToolCallOutputContentItem{ kind: kind, image_url: payload } }
		.input_audio { DynamicToolCallOutputContentItem{ kind: kind, audio_url: payload } }
	}
}
