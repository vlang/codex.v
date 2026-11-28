module dynamic_tools

// Direct representation of protocol/src/dynamic_tools.rs's internally tagged
// DynamicToolCallOutputContentItem at 8e694e955ae02ca737230a5468c55d5847074072.
// Its serde names are camelCase; the V tag selects the active payload field.
pub enum DynamicToolCallOutputContentItemKind {
	input_text
	input_image
	input_audio
}

pub struct DynamicToolCallOutputContentItem {
pub:
	kind      DynamicToolCallOutputContentItemKind
	text      string
	image_url string
	audio_url string
}

pub fn (item &DynamicToolCallOutputContentItem) clone() DynamicToolCallOutputContentItem {
	return match item.kind {
		.input_text {
			DynamicToolCallOutputContentItem{ kind: .input_text, text: item.text.clone() }
		}
		.input_image {
			DynamicToolCallOutputContentItem{ kind: .input_image, image_url: item.image_url.clone() }
		}
		.input_audio {
			DynamicToolCallOutputContentItem{ kind: .input_audio, audio_url: item.audio_url.clone() }
		}
	}
}
