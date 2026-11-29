module user_input

import std_path
import json2

fn owned_user_input_text(text &string) string {
	$if ownership ? {
		return text.to_owned()
	} $else {
		return text.clone()
	}
}

fn assert_user_input_placeholder_storage_is_independent(left &TextElement, right &TextElement) {
	if first := left.placeholder {
		if second := right.placeholder {
			assert first.str != second.str
		} else {
			assert false
		}
	} else {
		assert false
	}
}

fn test_placeholder_views_borrow_heap_owners_and_map_range_clones() {
	text_literal := 'Aé🦀Z'
	text := owned_user_input_text(&text_literal)
	placeholder_literal := '@task 🦀'
	mut element := TextElement.new(ByteRange{ start: 1, end: 7 }, owned_user_input_text(&placeholder_literal))
	prefix := '@'
	suffix := 'task 🦀'
	for _ in 0 .. 3 {
		view := element.placeholder(&text)
		assert view.has_value
		assert view.element == &element
		assert view.equals(&placeholder_literal)
		assert view.strip_prefix(&prefix).equals(&suffix)
		assert view.to_owned() == ?string(placeholder_literal)
		assert element.not_hidden_placeholder_for_conversion_only().to_owned() == ?string(placeholder_literal)
		assert text == text_literal
	}
	mut remapped := element.map_range(fn (range ByteRange) ByteRange {
		return ByteRange{ start: range.start + 2, end: range.end + 2 }
	})
	assert remapped.byte_range == ByteRange{ start: 3, end: 9 }
	assert_user_input_placeholder_storage_is_independent(&element, &remapped)
	remapped.set_placeholder(none)
	assert element.placeholder(&text).equals(&placeholder_literal)
	copy := element.clone()
	assert copy == element
	element.set_placeholder(none)
	assert copy.placeholder(&text).equals(&placeholder_literal)
	fallback := 'é🦀'
	for _ in 0 .. 3 {
		view := element.placeholder(&text)
		assert view.has_value
		assert view.text == &text
		assert view.equals(&fallback)
		assert view.to_owned() == ?string(fallback)
		assert !element.not_hidden_placeholder_for_conversion_only().has_value
		assert text == text_literal
	}
}

fn test_user_input_clone_and_wire_methods_preserve_heap_owners() {
	text_literal := 'hello 🦀'
	placeholder_literal := 'hello'
	image_literal := 'data:image/png;base64,AA'
	audio_literal := 'data:audio/wav;base64,AA'
	path_literal := 'images/🦀.png'
	name_literal := 'my skill'
	mention_literal := 'plugin://skill@market'
	inputs := [
		UserInput.from_variant(UserInputText{
			text:          owned_user_input_text(&text_literal)
			text_elements: [TextElement.new(ByteRange{ start: 0, end: 5 }, owned_user_input_text(&placeholder_literal))]
		}),
		UserInput.from_variant(UserInputImage{ image_url: owned_user_input_text(&image_literal), detail: .high }),
		UserInput.from_variant(UserInputLocalImage{ path: std_path.PathBuf.from(owned_user_input_text(&path_literal)) }),
		UserInput.from_variant(UserInputAudio{ audio_url: owned_user_input_text(&audio_literal) }),
		UserInput.from_variant(UserInputLocalAudio{ path: std_path.PathBuf.from(owned_user_input_text(&path_literal)) }),
		UserInput.from_variant(UserInputSkill{ name: owned_user_input_text(&name_literal), path: std_path.PathBuf.from(owned_user_input_text(&path_literal)) }),
		UserInput.from_variant(UserInputMention{ name: owned_user_input_text(&name_literal), path: owned_user_input_text(&mention_literal) }),
	]
	for index in 0 .. inputs.len {
		input := &inputs[index]
		for _ in 0 .. 3 {
			copied := input.clone()
			assert input.equals(&copied)
			wire := input.serialize_json() or { panic(err) }
			decoded := UserInput.deserialize_json(&wire) or { panic(err) }
			assert input.equals(&decoded)
			assert input.serialize_json() or { panic(err) } == wire
			assert json2.encode(input) == wire
			assert copied.serialize_json() or { panic(err) } == wire
		}
	}
	text_input := &inputs[0].variant
	if text_input is UserInputText {
		assert text_input.text == text_literal
		assert text_input.text_elements[0].placeholder(&text_input.text).equals(&placeholder_literal)
	} else {
		assert false
	}
}

fn test_user_input_wrapper_moves_the_enum_payload_without_cloning() {
	literal := 'owned enum payload'
	text := owned_user_input_text(&literal)
	bytes := text.str
	input := UserInput.from_variant(UserInputText{ text: text })
	variant := input.into_variant()
	if variant is UserInputText {
		assert variant.text == literal
		assert variant.text.str == bytes
	} else {
		assert false
	}
}

struct UserInputDebugRecorder {
	fail bool
mut:
	entries []string
}

fn (mut recorder UserInputDebugRecorder) debug_struct_field1_finish[T](name &string, field &string, _value &T) ! {
	if recorder.fail { return error('formatter failed') }
	recorder.entries << '${*name}:${*field}'
}

fn (mut recorder UserInputDebugRecorder) debug_struct_field2_finish[A, B](name &string, first_name &string, _first &A, second_name &string, second &B) ! {
	if recorder.fail { return error('formatter failed') }
	$if B is BorrowedUserInputDetail {
		if *name == 'Image' {
			assert second.value == none
		}
		if *name == 'LocalImage' {
			if detail := second.value {
				assert detail == .original
			} else {
				assert false
			}
		}
	}
	$if B is BorrowedTextElementOption {
		assert second.owner.byte_range == ByteRange{ start: 0, end: 5 }
	}
	recorder.entries << '${*name}:${*first_name},${*second_name}'
}

fn test_debug_derives_dispatch_borrowed_fields_and_propagate_errors() {
	literal := 'owned field'
	element := TextElement.new(ByteRange{ start: 0, end: 5 }, owned_user_input_text(&literal))
	mut recorder := UserInputDebugRecorder{}
	element.byte_range.debug_fmt(mut recorder) or { panic(err) }
	element.debug_fmt(mut recorder) or { panic(err) }
	inputs := [
		UserInput.from_variant(UserInputText{ text: owned_user_input_text(&literal), text_elements: [element.clone()] }),
		UserInput.from_variant(UserInputImage{ image_url: owned_user_input_text(&literal) }),
		UserInput.from_variant(UserInputLocalImage{ path: std_path.PathBuf.from(owned_user_input_text(&literal)), detail: .original }),
		UserInput.from_variant(UserInputAudio{ audio_url: owned_user_input_text(&literal) }),
		UserInput.from_variant(UserInputLocalAudio{ path: std_path.PathBuf.from(owned_user_input_text(&literal)) }),
		UserInput.from_variant(UserInputSkill{ name: owned_user_input_text(&literal), path: std_path.PathBuf.from(owned_user_input_text(&literal)) }),
		UserInput.from_variant(UserInputMention{ name: owned_user_input_text(&literal), path: owned_user_input_text(&literal) }),
	]
	for index in 0 .. inputs.len {
		input := &inputs[index]
		input.debug_fmt(mut recorder) or { panic(err) }
		mut failing := UserInputDebugRecorder{ fail: true }
		if _ := input.debug_fmt(mut failing) {
			assert false
		} else {
			assert err.msg() == 'formatter failed'
		}
		copied := input.clone()
		assert input.equals(&copied)
	}
	assert recorder.entries == [
		'ByteRange:start,end',
		'TextElement:byte_range,placeholder',
		'Text:text,text_elements',
		'Image:image_url,detail',
		'LocalImage:path,detail',
		'Audio:audio_url',
		'LocalAudio:path',
		'Skill:name,path',
		'Mention:name,path',
	]
	assert element.placeholder(&literal).equals(&literal)
}
