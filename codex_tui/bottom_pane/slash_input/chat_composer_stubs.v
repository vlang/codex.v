module slash_input

import codex_protocol.user_input
import codex_tui.bottom_pane.prompt_args

// STUB: `bottom_pane::chat_composer::slash_input::prepared_args`. The returned text is owned as
// the V lifetime adaptation for Rust's borrowed `&str` result.
pub fn prepared_args(prepared_text &string) ?(string, int) {
	_, prepared_rest, prepared_rest_offset := prompt_args.parse_slash_name(prepared_text) or { return none }
	// The V command parser uses signed string indices at its slice boundary.
	return prepared_rest, int(prepared_rest_offset)
}

// STUB: `bottom_pane::chat_composer::slash_input::args_elements`; translates full-text element
// byte ranges into command-argument-relative ranges.
pub fn args_elements(rest &string, rest_offset int,
	text_elements &[]user_input.TextElement) []user_input.TextElement {
	if rest.len == 0 || text_elements.len == 0 {
		return []
	}
	mut result := []user_input.TextElement{}
	for element in *text_elements {
		if element.byte_range.end <= uint(rest_offset) {
			continue
		}
		start := if element.byte_range.start > uint(rest_offset) {
			element.byte_range.start - uint(rest_offset)
		} else {
			uint(0)
		}
		remaining_end := element.byte_range.end - uint(rest_offset)
		end := if remaining_end < uint(rest.len) { remaining_end } else { uint(rest.len) }
		if start >= uint(rest.len) || start >= end {
			continue
		}
		result << element.map_range(fn [start, end] (_ user_input.ByteRange) user_input.ByteRange {
			return user_input.ByteRange{ start: start, end: end }
		})
	}
	return result
}
