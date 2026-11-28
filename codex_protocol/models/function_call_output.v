module models

import codex_protocol.dynamic_tools

// Source: codex-rs/protocol/src/models.rs at
// 8e694e955ae02ca737230a5468c55d5847074072. This file translates the
// FunctionCallOutputContentItem, FunctionCallOutputBody and FunctionCallOutputPayload
// declarations and their implementations, together with DEFAULT_IMAGE_DETAIL.
pub const default_image_detail = ImageDetail.high

// Rust str::trim uses the Unicode White_Space property rather than V's
// ASCII-only trim_space. This is the same set used by the translated login code.
const function_output_whitespace = '\u0009\u000a\u000b\u000c\u000d\u0020\u0085\u00a0\u1680\u2000\u2001\u2002\u2003\u2004\u2005\u2006\u2007\u2008\u2009\u200a\u2028\u2029\u202f\u205f\u3000'

// V uses an explicit discriminant for the Rust enum's four payload variants.
pub enum FunctionCallOutputContentItemKind {
	input_text
	input_image
	input_audio
	encrypted_content
}

// Responses API compatible content items that can be returned by a tool call.
// This is a subset of ContentItem with the types we support as function call outputs.
pub struct FunctionCallOutputContentItem {
pub:
	kind FunctionCallOutputContentItemKind
	// Do not rename, these are serialized and used directly in the responses API.
	text string
	// Do not rename, these are serialized and used directly in the responses API.
	image_url string
	detail    ?ImageDetail
	// Do not rename, these are serialized and used directly in the responses API.
	audio_url         string
	encrypted_content string
}

// Converts structured function-call output content into plain text for
// human-readable surfaces.
//
// This conversion is intentionally lossy:
// - only `input_text` items are included
// - image and audio items are ignored
//
// We use this helper where callers still need a string representation (for
// example telemetry previews or legacy string-only output paths) while keeping
// the original multimodal `content_items` as the authoritative payload sent to
// the model.
pub fn function_call_output_content_items_to_text(content_items &[]FunctionCallOutputContentItem) ?string {
	mut text_segments := []&string{}
	for index in 0 .. content_items.len {
		item := &(*content_items)[index]
		match item.kind {
			.input_text {
				if item.text.trim(function_output_whitespace).len > 0 {
					text_segments << &item.text
				}
			}
			.input_image, .input_audio, .encrypted_content {}
		}
	}
	if text_segments.len == 0 { return none }
	// Expand the source's slice::join over borrowed strings. V's string-array
	// join cannot accept []&string; only the joined result owns these bytes.
	mut joined := ''
	for index, text in text_segments {
		if index > 0 { joined += '\n' }
		joined += *text
	}
	return joined
}

pub fn FunctionCallOutputContentItem.from_dynamic(item dynamic_tools.DynamicToolCallOutputContentItem) FunctionCallOutputContentItem {
	return match item.kind {
		.input_text { FunctionCallOutputContentItem{ kind: .input_text, text: item.text } }
		.input_image {
			FunctionCallOutputContentItem{ kind: .input_image, image_url: item.image_url, detail: default_image_detail }
		}
		.input_audio {
			FunctionCallOutputContentItem{ kind: .input_audio, audio_url: item.audio_url }
		}
	}
}

// The payload we send back to OpenAI when reporting a tool call result.
//
// `body` serializes directly as the wire value for `function_call_output.output`.
// `success` remains internal metadata for downstream handling.
pub struct FunctionCallOutputPayload {
pub mut:
	body    FunctionCallOutputBody
	success ?bool
}

pub enum FunctionCallOutputBodyKind {
	text
	content_items
}

// The default zero value is Rust's Text(String::new()). The discriminant
// selects the only active payload, matching the untagged Rust enum.
pub struct FunctionCallOutputBody {
pub mut:
	kind          FunctionCallOutputBodyKind
	text          string
	content_items []FunctionCallOutputContentItem
}

// Best-effort conversion of a function-call output body to plain text for
// human-readable surfaces.
//
// This conversion is intentionally lossy when the body contains content
// items: image entries are dropped and text entries are joined with
// newlines.
pub fn (body &FunctionCallOutputBody) to_text() ?string {
	return match body.kind {
		.text { body.text.clone() }
		.content_items { function_call_output_content_items_to_text(&body.content_items) }
	}
}

pub fn FunctionCallOutputPayload.from_text(content string) FunctionCallOutputPayload {
	return FunctionCallOutputPayload{ body: FunctionCallOutputBody{ kind: .text, text: content }, success: none }
}

pub fn FunctionCallOutputPayload.from_content_items(content_items []FunctionCallOutputContentItem) FunctionCallOutputPayload {
	return FunctionCallOutputPayload{ body: FunctionCallOutputBody{ kind: .content_items, content_items: content_items }, success: none }
}

// V cannot express Rust's optional borrowed str/slice safely as an Option of
// a resource reference. Presence-tagged views retain the original owner.
pub struct BorrowedFunctionOutputText {
pub:
	has_value bool
	value     &string = unsafe { nil }
}

pub struct BorrowedFunctionOutputItems {
pub:
	has_value bool
	body      &FunctionCallOutputBody = unsafe { nil }
}

pub struct MutableFunctionOutputItems {
pub:
	has_value bool
pub mut:
	body &FunctionCallOutputBody = unsafe { nil }
}

pub fn (output &FunctionCallOutputPayload) text_content() BorrowedFunctionOutputText {
	return match output.body.kind {
		.text { BorrowedFunctionOutputText{ has_value: true, value: &output.body.text } }
		.content_items { BorrowedFunctionOutputText{} }
	}
}

pub fn (output &FunctionCallOutputPayload) content_items() BorrowedFunctionOutputItems {
	return match output.body.kind {
		.text { BorrowedFunctionOutputItems{} }
		.content_items { BorrowedFunctionOutputItems{ has_value: true, body: &output.body } }
	}
}

pub fn (mut output FunctionCallOutputPayload) content_items_mut() MutableFunctionOutputItems {
	return match output.body.kind {
		.text { MutableFunctionOutputItems{} }
		.content_items { MutableFunctionOutputItems{ has_value: true, body: &output.body } }
	}
}

// Explicit equivalents of the source's derived Clone implementations.
pub fn (item &FunctionCallOutputContentItem) clone() FunctionCallOutputContentItem {
	return match item.kind {
		.input_text { FunctionCallOutputContentItem{ kind: .input_text, text: item.text.clone() } }
		.input_image {
			FunctionCallOutputContentItem{ kind: .input_image, image_url: item.image_url.clone(), detail: item.detail }
		}
		.input_audio {
			FunctionCallOutputContentItem{ kind: .input_audio, audio_url: item.audio_url.clone() }
		}
		.encrypted_content {
			FunctionCallOutputContentItem{ kind: .encrypted_content, encrypted_content: item.encrypted_content.clone() }
		}
	}
}

pub fn (body &FunctionCallOutputBody) clone() FunctionCallOutputBody {
	match body.kind {
		.text { return FunctionCallOutputBody{ kind: .text, text: body.text.clone() } }
		.content_items {
			mut items := []FunctionCallOutputContentItem{cap: body.content_items.len}
			for index in 0 .. body.content_items.len { items << body.content_items[index].clone() }
			return FunctionCallOutputBody{ kind: .content_items, content_items: items }
		}
	}
}

pub fn (output &FunctionCallOutputPayload) clone() FunctionCallOutputPayload {
	return FunctionCallOutputPayload{ body: output.body.clone(), success: output.success }
}
