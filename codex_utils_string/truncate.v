// Utilities for truncating large chunks of output while preserving a prefix
// and suffix on UTF-8 boundaries.
module codex_utils_string

import strings

const approx_bytes_per_token = usize(4)

// Truncate a string to max_bytes using a character-count marker.
pub fn truncate_middle_chars(s &string, max_bytes usize) string {
	return truncate_with_byte_estimate(s, max_bytes, /*use_tokens*/
		false)
}

// Truncate the middle of a UTF-8 string to at most max_tokens approximate
// tokens, preserving the beginning and the end. Returns the possibly
// truncated string and Some(original_token_count) if truncation occurred;
// otherwise returns the original string and None.
pub fn truncate_middle_with_token_budget(s &string, max_tokens usize) (string, ?u64) {
	if s.len == 0 {
		return '', none
	}
	if max_tokens > 0 && usize(s.len) <= approx_bytes_for_tokens(max_tokens) {
		return s.clone(), none
	}
	truncated := truncate_with_byte_estimate(s, approx_bytes_for_tokens(max_tokens),
		/*use_tokens*/
		true)
	total_tokens := u64(approx_token_count(s))
	if truncated == *s {
		return truncated, none
	}
	return truncated, total_tokens
}

fn truncate_with_byte_estimate(s &string, max_bytes usize, use_tokens bool) string {
	if s.len == 0 {
		return ''
	}
	total_chars := usize(s.runes().len)
	if max_bytes == 0 {
		return format_truncation_marker(use_tokens,
			removed_units(use_tokens, usize(s.len), total_chars))
	}
	if usize(s.len) <= max_bytes {
		return s.clone()
	}
	total_bytes := usize(s.len)
	left_budget, right_budget := split_budget(max_bytes)
	removed_chars, left, right := split_string(s, left_budget, right_budget)
	marker := format_truncation_marker(use_tokens,
		removed_units(use_tokens, total_bytes - max_bytes, removed_chars))
	return assemble_truncated_output(&left, &right, &marker)
}

pub fn approx_token_count(text &string) usize {
	length := usize(text.len)
	maximum := ~usize(0)
	rounded := if length > maximum - (approx_bytes_per_token - 1) {
		maximum
	} else {
		length + approx_bytes_per_token - 1
	}
	return rounded / approx_bytes_per_token
}

pub fn approx_bytes_for_tokens(tokens usize) usize {
	maximum := ~usize(0)
	if tokens > maximum / approx_bytes_per_token {
		return maximum
	}
	return tokens * approx_bytes_per_token
}

pub fn approx_tokens_from_byte_count(bytes usize) u64 {
	bytes_u64 := u64(bytes)
	maximum := ~u64(0)
	rounding := u64(approx_bytes_per_token - 1)
	rounded := if bytes_u64 > maximum - rounding { maximum } else { bytes_u64 + rounding }
	return rounded / u64(approx_bytes_per_token)
}

// V has no borrowed string-slice return, so both returned fragments own their
// bytes. The input remains borrowed and reusable.
fn split_string(s &string, beginning_bytes usize, end_bytes usize) (usize, string, string) {
	if s.len == 0 {
		return 0, '', ''
	}
	length := usize(s.len)
	tail_start_target := if end_bytes > length { usize(0) } else { length - end_bytes }
	mut prefix_end := 0
	mut suffix_start := s.len
	mut removed_chars := usize(0)
	mut suffix_started := false
	mut index := 0
	for ch in s.runes() {
		char_end := index + utf8_width(ch)
		if usize(char_end) <= beginning_bytes {
			prefix_end = char_end
			index = char_end
			continue
		}
		if usize(index) >= tail_start_target {
			if !suffix_started {
				suffix_start = index
				suffix_started = true
			}
			index = char_end
			continue
		}
		removed_chars++
		index = char_end
	}
	if suffix_start < prefix_end {
		suffix_start = prefix_end
	}
	before := (*s)[..prefix_end].clone()
	after := (*s)[suffix_start..].clone()
	return removed_chars, before, after
}

fn split_budget(budget usize) (usize, usize) {
	left := budget / 2
	return left, budget - left
}

fn format_truncation_marker(use_tokens bool, removed_count u64) string {
	if use_tokens {
		return '…${removed_count} tokens truncated…'
	}
	return '…${removed_count} chars truncated…'
}

fn removed_units(use_tokens bool, removed_bytes usize, removed_chars usize) u64 {
	if use_tokens {
		return approx_tokens_from_byte_count(removed_bytes)
	}
	return u64(removed_chars)
}

fn assemble_truncated_output(prefix &string, suffix &string, marker &string) string {
	mut out := strings.new_builder(prefix.len + marker.len + suffix.len + 1)
	out.write_string(*prefix)
	out.write_string(*marker)
	out.write_string(*suffix)
	return out.str()
}
