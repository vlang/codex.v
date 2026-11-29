module user_input

import codex_protocol.models
import std_ops
import std_path

// Translated from protocol/src/user_input.rs at Codex
// 8e694e955ae02ca737230a5468c55d5847074072. Typed V payloads represent the
// non_exhaustive Rust enum. Serde's internal tag is `type`, with snake_case
// variant names. TS/JsonSchema describe the same fields; their compile-time
// generators are outside this runtime translation.

// Conservative cap so one user message cannot monopolize a large context window.
pub const max_user_input_text_chars = uint(1) << 20

// User input
@[noinit]
pub struct UserInput {
pub mut:
	variant UserInputVariant
}

// Keep the enum's owned payload in a wrapper: pinned V json2 processes sum
// types before custom encoders and would otherwise inject its own `_type` tag.
pub type UserInputVariant = UserInputText
	| UserInputImage
	| UserInputLocalImage
	| UserInputAudio
	| UserInputLocalAudio
	| UserInputSkill
	| UserInputMention

// Constructing and consuming this wrapper correspond to constructing and
// matching the source enum; neither operation clones the selected payload.
pub fn UserInput.from_variant(variant UserInputVariant) UserInput {
	return UserInput{ variant: variant }
}

pub fn (input UserInput) into_variant() UserInputVariant {
	return input.variant
}

pub struct UserInputText {
pub mut:
	text string
	// UI-defined spans within `text` that should be treated as special elements.
	// These are byte ranges into the UTF-8 `text` buffer and are used to render
	// or persist rich input markers (e.g., image placeholders) across history
	// and resume without mutating the literal text.
	// serde(default): an omitted field is an empty Vec, but null is invalid.
	text_elements []TextElement
}

// Pre-encoded data: URI image.
pub struct UserInputImage {
pub mut:
	image_url string
	// serde(default, skip_serializing_if = "Option::is_none"), ts(optional).
	detail ?models.ImageDetail
}

// Local image path provided by the user. This will be converted to an
// `Image` variant (base64 data URL) during request serialization.
pub struct UserInputLocalImage {
pub mut:
	path std_path.PathBuf
	// serde(default, skip_serializing_if = "Option::is_none"), ts(optional).
	detail ?models.ImageDetail
}

// Pre-encoded audio data URI forwarded to the Responses API.
pub struct UserInputAudio {
pub mut:
	audio_url string
}

// Local audio path converted to an `Audio` data URI during request serialization.
pub struct UserInputLocalAudio {
pub mut:
	path std_path.PathBuf
}

// Skill selected by the user (name + path to SKILL.md).
pub struct UserInputSkill {
pub mut:
	name string
	path std_path.PathBuf
}

// Explicit structured mention selected by the user.
//
// `path` identifies the exact mention target, for example
// `app://<connector-id>` or `plugin://<plugin-name>@<marketplace-name>`.
pub struct UserInputMention {
pub mut:
	name string
	path string
}

pub struct TextElement {
pub mut:
	// Byte range in the parent `text` buffer that this element occupies.
	byte_range ByteRange
mut:
	// Optional human-readable placeholder for the element, displayed in the UI.
	placeholder ?string
}

pub fn TextElement.new(byte_range ByteRange, placeholder ?string) TextElement {
	return TextElement{ byte_range: byte_range, placeholder: placeholder }
}

// Returns a copy of this element with a remapped byte range.
//
// The placeholder is preserved as-is; callers must ensure the new range
// still refers to the same logical element (and same placeholder)
// within the new text.
pub fn (element &TextElement) map_range(mapper fn (ByteRange) ByteRange) TextElement {
	range := mapper(element.byte_range)
	if placeholder := element.placeholder {
		return TextElement.new(range, placeholder.clone())
	}
	return TextElement.new(range, none)
}

pub fn (mut element TextElement) set_placeholder(placeholder ?string) {
	element.placeholder = placeholder
}

// Returns the stored placeholder without falling back to the text buffer.
//
// This must only be used inside From<TextElement> implementations on equivalent
// protocol types where the source text is unavailable. Prefer `placeholder(text)`
// everywhere else.
// V spells the source's doc(hidden) leading-underscore method with `not_hidden_`.
pub fn (element &TextElement) not_hidden_placeholder_for_conversion_only() BorrowedTextElementPlaceholder {
	if placeholder := element.placeholder {
		return BorrowedTextElementPlaceholder{
			has_value: true
			element:   element
			stored:    true
			range:     ByteRange{ end: uint(placeholder.len) }
		}
	}
	return BorrowedTextElementPlaceholder{}
}

pub fn (element &TextElement) placeholder(text &string) BorrowedTextElementPlaceholder {
	if placeholder := element.placeholder {
		return BorrowedTextElementPlaceholder{
			has_value: true
			element:   element
			stored:    true
			range:     ByteRange{ end: uint(placeholder.len) }
		}
	}
	// Rust str::get(Range<usize>) checks ordering, bounds, and both UTF-8
	// character boundaries. Check before narrowing offsets to V string indices.
	range := element.byte_range
	if range.start > range.end || range.end > uint(text.len) {
		return BorrowedTextElementPlaceholder{}
	}
	if !is_char_boundary(text, range.start) || !is_char_boundary(text, range.end) {
		return BorrowedTextElementPlaceholder{}
	}
	return BorrowedTextElementPlaceholder{ has_value: true, text: text, range: range }
}

pub struct ByteRange {
pub mut:
	// Start byte offset (inclusive) within the UTF-8 text buffer.
	start uint
	// End byte offset (exclusive) within the UTF-8 text buffer.
	end uint
}

// Rust usize is the pointer-sized unsigned V uint. Range conversion does not
// validate ordering; str::get performs that check when a range is dereferenced.
pub fn ByteRange.from_range(range std_ops.Range[uint]) ByteRange {
	return ByteRange{ start: range.start, end: range.end }
}

// V cannot safely return Option<&str> into an owning optional String. This
// presence-tagged view retains the element or text owner and a validated range;
// constructing and inspecting it does not copy or take either owner's bytes.
@[noinit]
pub struct BorrowedTextElementPlaceholder {
	element &TextElement = unsafe { nil }
	text    &string      = unsafe { nil }
	range   ByteRange
	stored  bool
pub:
	has_value bool
}

// Option<&str>::map(str::to_owned/to_string) is the explicit owned boundary.
// V's substring operation already allocates the resulting owned string.
pub fn (view &BorrowedTextElementPlaceholder) to_owned() ?string {
	if !view.has_value { return none }
	if view.stored {
		if placeholder := view.element.placeholder {
			return placeholder[int(view.range.start)..int(view.range.end)]
		}
		return none
	}
	return (*view.text)[int(view.range.start)..int(view.range.end)]
}

// Option<&str> == Some(other), without allocating a temporary string.
pub fn (view &BorrowedTextElementPlaceholder) equals(other &string) bool {
	if !view.has_value || view.range.end - view.range.start != uint(other.len) { return false }
	if view.stored {
		if placeholder := view.element.placeholder {
			return range_starts_with(&placeholder, view.range, other)
		}
		return false
	}
	return range_starts_with(view.text, view.range, other)
}

// Option<&str>::and_then(str::strip_prefix) preserves the borrowed owner.
pub fn (view &BorrowedTextElementPlaceholder) strip_prefix(prefix &string) BorrowedTextElementPlaceholder {
	if !view.has_value || uint(prefix.len) > view.range.end - view.range.start {
		return BorrowedTextElementPlaceholder{}
	}
	if view.stored {
		if placeholder := view.element.placeholder {
			if !range_starts_with(&placeholder, view.range, prefix) {
				return BorrowedTextElementPlaceholder{}
			}
		} else {
			return BorrowedTextElementPlaceholder{}
		}
	} else if !range_starts_with(view.text, view.range, prefix) {
		return BorrowedTextElementPlaceholder{}
	}
	return BorrowedTextElementPlaceholder{
		has_value: true
		element:   view.element
		text:      view.text
		range:     ByteRange{ start: view.range.start + uint(prefix.len), end: view.range.end }
		stored:    view.stored
	}
}

fn range_starts_with(text &string, range ByteRange, prefix &string) bool {
	for offset in 0 .. prefix.len {
		if (*text)[int(range.start) + offset] != (*prefix)[offset] { return false }
	}
	return true
}

fn is_char_boundary(text &string, offset uint) bool {
	return offset == uint(text.len) || ((*text)[int(offset)] & 0xc0) != 0x80
}
