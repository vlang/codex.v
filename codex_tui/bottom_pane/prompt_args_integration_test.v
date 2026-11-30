module bottom_pane

import codex_protocol.user_input
import codex_tui.app_event_sender
import crossterm.event

fn owned_prompt_integration_string(value string) string {
	$if ownership ? {
		return value.to_owned()
	} $else {
		return value.clone()
	}
}

// The canonical prompt parser must feed byte offsets into actual composer dispatch.
// Both separators are three-byte Unicode whitespace characters. Keeping the image
// element checks that parsing trims the separator and rebases its full-text range.
fn test_composer_plan_preserves_element_ranges_after_unicode_command_separator() {
	mut composer := ChatComposer.new(true, app_event_sender.AppEventSender{}, false,
		owned_prompt_integration_string('Ask Codex to do anything'), false)
	composer.set_collaboration_modes_enabled(true)
	full_text := owned_prompt_integration_string('/plan\u2003\u3000[Image #1]')
	placeholder := owned_prompt_integration_string('[Image #1]')
	start := full_text.len - placeholder.len
	composer.set_text_content(full_text.clone(), [user_input.TextElement.new(user_input.ByteRange{
		start: uint(start)
		end:   uint(full_text.len)
	}, placeholder.clone())], [])

	result, _ := composer.handle_key_event(event.KeyEvent.new(event.key_code_enter,
		event.key_modifiers_none))
	assert result.kind == .command_with_args
	assert result.command.command() == 'plan'
	assert result.text == placeholder
	assert result.text_elements.len == 1
	assert result.text_elements[0].byte_range == user_input.ByteRange{
		start: 0
		end:   uint(placeholder.len)
	}
	assert full_text[start..] == placeholder
	// Rust dispatch keeps the draft until the command requests prepared arguments.
	assert composer.current_text() == full_text
	prepared := composer.prepare_inline_args_submission(false) or { panic('missing inline arguments') }
	assert prepared.text == placeholder
	assert prepared.elements.len == 1
	assert prepared.elements[0].byte_range == user_input.ByteRange{
		start: 0
		end:   uint(placeholder.len)
	}
	assert composer.current_text() == ''
}

// Mapping regression for chat_composer.rs's usize::checked_add_signed calls.
// ByteRange retains the complete pointer-sized unsigned domain even though
// V string indices and the source's signed shift use int/isize.
fn test_text_element_shift_preserves_checked_unsigned_offsets() {
	placeholder := owned_prompt_integration_string('element placeholder')
	large := ChatComposer.shift_text_element(user_input.TextElement.new(user_input.ByteRange{
		start: ~uint(0) - 2
		end:   ~uint(0)
	}, placeholder.clone()), 0) or { panic('large range was narrowed') }
	assert large.byte_range == user_input.ByteRange{ start: ~uint(0) - 2, end: ~uint(0) }
	assert large.placeholder(&placeholder).equals(&placeholder)
	assert ChatComposer.shift_text_element(user_input.TextElement.new(user_input.ByteRange{
		start: 0
		end:   1
	}, placeholder.clone()), -1) == none
	assert ChatComposer.shift_text_element(user_input.TextElement.new(user_input.ByteRange{
		start: ~uint(0) - 2
		end:   ~uint(0)
	}, placeholder.clone()), 1) == none
	sign_bit := uint(1) << (sizeof(uint) * 8 - 1)
	minimum_shift := -int(sign_bit - 1) - 1
	shifted := ChatComposer.shift_text_element(user_input.TextElement.new(user_input.ByteRange{
		start: sign_bit
		end:   sign_bit + 1
	}, placeholder.clone()), minimum_shift) or { panic('minimum signed shift failed') }
	assert shifted.byte_range == user_input.ByteRange{ start: 0, end: 1 }
	assert shifted.placeholder(&placeholder).equals(&placeholder)
	assert placeholder == 'element placeholder'
}

// The optional placeholder is borrowed for queue lookup, then either dropped
// with the expanded paste or moved into the preserved element, as in Rust.
fn test_paste_expansion_borrows_then_consumes_owned_placeholders() {
	text := owned_prompt_integration_string('[P] [X]')
	mut elements := [
		user_input.TextElement.new(user_input.ByteRange{ start: 0, end: 3 }, owned_prompt_integration_string('[P]')),
		user_input.TextElement.new(user_input.ByteRange{ start: 4, end: 7 }, owned_prompt_integration_string('[X]')),
	]
	pending := [PendingPaste{
		placeholder: owned_prompt_integration_string('[P]')
		actual:      owned_prompt_integration_string('pasted')
	}]
	expanded, retained := ChatComposer.expand_pending_pastes(&text, mut elements, &pending)
	assert expanded == 'pasted [X]'
	assert retained.len == 1
	assert retained[0].byte_range == user_input.ByteRange{ start: 7, end: 10 }
	placeholder := '[X]'
	assert retained[0].placeholder(&expanded).equals(&placeholder)
	assert text == '[P] [X]'
	assert pending[0].placeholder == '[P]'
	assert pending[0].actual == 'pasted'
}
