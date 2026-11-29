module user_input

import codex_protocol.models

// Explicit expansions of the source's derived Clone and PartialEq. ByteRange
// is Copy; every owned string, PathBuf, and TextElement is cloned only at the
// corresponding Rust derive(Clone) boundary.
pub fn (range ByteRange) clone() ByteRange {
	return range
}

pub fn (element &TextElement) clone() TextElement {
	if placeholder := element.placeholder {
		return TextElement.new(element.byte_range, placeholder.clone())
	}
	return TextElement.new(element.byte_range, none)
}

pub fn (element &TextElement) == (other &TextElement) bool {
	if element.byte_range != other.byte_range { return false }
	if placeholder := element.placeholder {
		if other_placeholder := other.placeholder { return placeholder == other_placeholder }
		return false
	}
	return other.placeholder == none
}

pub fn (input &UserInput) clone() UserInput {
	value := &input.variant
	match value {
		UserInputText {
			text := value.text.clone()
			mut elements := []TextElement{cap: value.text_elements.len}
			for index in 0 .. value.text_elements.len {
				elements << value.text_elements[index].clone()
			}
			return UserInput.from_variant(UserInputText{ text: text, text_elements: elements })
		}
		UserInputImage {
			return UserInput.from_variant(UserInputImage{ image_url: value.image_url.clone(), detail: value.detail })
		}
		UserInputLocalImage {
			return UserInput.from_variant(UserInputLocalImage{ path: value.path.clone(), detail: value.detail })
		}
		UserInputAudio {
			return UserInput.from_variant(UserInputAudio{ audio_url: value.audio_url.clone() })
		}
		UserInputLocalAudio {
			return UserInput.from_variant(UserInputLocalAudio{ path: value.path.clone() })
		}
		UserInputSkill {
			return UserInput.from_variant(UserInputSkill{ name: value.name.clone(), path: value.path.clone() })
		}
		UserInputMention {
			return UserInput.from_variant(UserInputMention{ name: value.name.clone(), path: value.path.clone() })
		}
	}
}

// Rust PathBuf equality compares lexical path components rather than bytes.
// The explicit sum-type comparator therefore delegates to the path owner.
pub fn (input &UserInput) equals(other &UserInput) bool {
	value := &input.variant
	other_value := &other.variant
	match value {
		UserInputText {
			if other_value is UserInputText {
				return value.text == other_value.text && value.text_elements == other_value.text_elements
			}
		}
		UserInputImage {
			if other_value is UserInputImage {
				return value.image_url == other_value.image_url && value.detail == other_value.detail
			}
		}
		UserInputLocalImage {
			if other_value is UserInputLocalImage {
				return value.path.equals(&other_value.path) && value.detail == other_value.detail
			}
		}
		UserInputAudio {
			if other_value is UserInputAudio { return value.audio_url == other_value.audio_url }
		}
		UserInputLocalAudio {
			if other_value is UserInputLocalAudio { return value.path.equals(&other_value.path) }
		}
		UserInputSkill {
			if other_value is UserInputSkill {
				return value.name == other_value.name && value.path.equals(&other_value.path)
			}
		}
		UserInputMention {
			if other_value is UserInputMention {
				return value.name == other_value.name && value.path == other_value.path
			}
		}
	}
	return false
}

pub fn (input &UserInput) == (other &UserInput) bool {
	return input.equals(other)
}

// An owner-retaining view represents Debug's &Option<String>. ImageDetail's
// Option is Copy-equivalent, so its value safely supplies the formatter view.
// The caller supplies the formatter, preserving Rust's formatting/error
// boundary rather than replacing Debug with a new JSON/string formatter.
pub struct BorrowedTextElementOption {
pub:
	owner &TextElement
}

pub struct BorrowedUserInputDetail {
pub:
	value ?models.ImageDetail
}

pub fn (range ByteRange) debug_fmt[F](mut formatter F) ! {
	type_name := 'ByteRange'
	start_field := 'start'
	end_field := 'end'
	formatter.debug_struct_field2_finish(&type_name, &start_field, &range.start, &end_field, &range.end)!
}

pub fn (element &TextElement) debug_fmt[F](mut formatter F) ! {
	type_name := 'TextElement'
	range_field := 'byte_range'
	placeholder_field := 'placeholder'
	placeholder := BorrowedTextElementOption{ owner: element }
	formatter.debug_struct_field2_finish(&type_name, &range_field, &element.byte_range, &placeholder_field, &placeholder)!
}

pub fn (input &UserInput) debug_fmt[F](mut formatter F) ! {
	value := &input.variant
	match value {
		UserInputText {
			name := 'Text'
			text_field := 'text'
			elements_field := 'text_elements'
			formatter.debug_struct_field2_finish(&name, &text_field, &value.text, &elements_field, &value.text_elements)!
		}
		UserInputImage {
			name := 'Image'
			url_field := 'image_url'
			detail_field := 'detail'
			detail := BorrowedUserInputDetail{ value: value.detail }
			formatter.debug_struct_field2_finish(&name, &url_field, &value.image_url, &detail_field, &detail)!
		}
		UserInputLocalImage {
			name := 'LocalImage'
			path_field := 'path'
			detail_field := 'detail'
			detail := BorrowedUserInputDetail{ value: value.detail }
			formatter.debug_struct_field2_finish(&name, &path_field, &value.path, &detail_field, &detail)!
		}
		UserInputAudio {
			name := 'Audio'
			url_field := 'audio_url'
			formatter.debug_struct_field1_finish(&name, &url_field, &value.audio_url)!
		}
		UserInputLocalAudio {
			name := 'LocalAudio'
			path_field := 'path'
			formatter.debug_struct_field1_finish(&name, &path_field, &value.path)!
		}
		UserInputSkill {
			name := 'Skill'
			name_field := 'name'
			path_field := 'path'
			formatter.debug_struct_field2_finish(&name, &name_field, &value.name, &path_field, &value.path)!
		}
		UserInputMention {
			name := 'Mention'
			name_field := 'name'
			path_field := 'path'
			formatter.debug_struct_field2_finish(&name, &name_field, &value.name, &path_field, &value.path)!
		}
	}
}
