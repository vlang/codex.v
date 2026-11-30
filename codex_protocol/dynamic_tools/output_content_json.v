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
	return output_content_from_field(raw_input(text)!)
}
