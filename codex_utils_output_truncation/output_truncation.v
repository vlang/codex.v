// Shared byte/token truncation for tool and exec output.
module codex_utils_output_truncation

import codex_protocol
import codex_protocol.models
import codex_utils_string

// V exposes Rust's re-exported functions through forwarding declarations.
pub fn approx_bytes_for_tokens(tokens usize) usize {
	return codex_utils_string.approx_bytes_for_tokens(tokens)
}

pub fn approx_token_count(content &string) usize {
	return codex_utils_string.approx_token_count(content)
}

pub fn approx_tokens_from_byte_count(bytes usize) u64 {
	return codex_utils_string.approx_tokens_from_byte_count(bytes)
}

pub type TruncationPolicy = codex_protocol.TruncationPolicy

pub fn formatted_truncate_text(content &string, policy TruncationPolicy) string {
	if usize(content.len) <= policy.byte_budget() {
		return content.clone()
	}

	original_token_count := approx_token_count(content)
	// Rust str::lines recognizes LF and CRLF, omits the final empty segment,
	// and does not split on a lone CR (unlike V's split_into_lines).
	total_lines := content.count('\n') + int(content.len > 0 && !content.ends_with('\n'))
	result := truncate_text(content, policy)
	return 'Warning: truncated output (original token count: ${original_token_count})\nTotal output lines: ${total_lines}\n\n${result}'
}

pub fn truncate_text(content &string, policy TruncationPolicy) string {
	match policy.kind {
		.bytes {
			return codex_utils_string.truncate_middle_chars(content, policy.limit)
		}
		.tokens {
			text, _ := codex_utils_string.truncate_middle_with_token_budget(content, policy.limit)
			return text
		}
	}
}

// Applies the existing byte/token budget without changing success metadata or media ordering.
pub fn truncate_function_output_payload(mut output models.FunctionCallOutputPayload, policy TruncationPolicy, estimate_audio_token_count fn (&string) usize) {
	match output.body.kind {
		.text {
			output.body.text = truncate_text(&output.body.text, policy)
		}
		.content_items {
			output.body.content_items = truncate_function_output_items_with_policy(&output.body.content_items,
				policy, estimate_audio_token_count)
		}
	}
}

pub fn formatted_truncate_text_content_items_with_policy(items &[]models.FunctionCallOutputContentItem, policy TruncationPolicy) ([]models.FunctionCallOutputContentItem, ?usize) {
	mut text_segments := []&string{}
	for index in 0 .. items.len {
		item := &(*items)[index]
		match item.kind {
			.input_text { text_segments << &item.text }
			.input_image, .input_audio, .encrypted_content {}
		}
	}

	if text_segments.len == 0 {
		// Rust slice::to_vec clones each owned item, including its strings.
		return items.map(it.clone()), none
	}

	mut combined := ''
	for text in text_segments {
		if combined.len > 0 {
			combined += '\n'
		}
		combined += *text
	}

	if usize(combined.len) <= policy.byte_budget() {
		return items.map(it.clone()), none
	}

	original_token_count := approx_token_count(&combined)
	mut out := [models.FunctionCallOutputContentItem{
		kind: .input_text
		text: formatted_truncate_text(&combined, policy)
	}]
	for index in 0 .. items.len {
		item := &(*items)[index]
		match item.kind {
			.input_image {
				out << models.FunctionCallOutputContentItem{
					kind:      .input_image
					image_url: item.image_url.clone()
					detail:    item.detail
				}
			}
			.input_audio {
				out << models.FunctionCallOutputContentItem{
					kind:      .input_audio
					audio_url: item.audio_url.clone()
				}
			}
			.encrypted_content {
				out << models.FunctionCallOutputContentItem{
					kind:              .encrypted_content
					encrypted_content: item.encrypted_content.clone()
				}
			}
			.input_text {}
		}
	}

	return out, original_token_count
}

pub fn truncate_function_output_items_with_policy(items &[]models.FunctionCallOutputContentItem, policy TruncationPolicy, estimate_audio_token_count fn (&string) usize) []models.FunctionCallOutputContentItem {
	mut out := []models.FunctionCallOutputContentItem{cap: items.len}
	mut remaining_budget := match policy.kind {
		.bytes { policy.byte_budget() }
		.tokens { policy.token_budget() }
	}
	mut omitted_text_items := usize(0)
	mut omitted_audio_items := usize(0)

	for index in 0 .. items.len {
		item := &(*items)[index]
		match item.kind {
			.input_text {
				// Empty text contributes no model content but still consumes an API array slot.
				if item.text.len == 0 {
					continue
				}
				if remaining_budget == 0 {
					omitted_text_items++
					continue
				}

				cost := match policy.kind {
					.bytes { usize(item.text.len) }
					.tokens { approx_token_count(&item.text) }
				}

				if cost <= remaining_budget {
					out << models.FunctionCallOutputContentItem{
						kind: .input_text
						text: item.text.clone()
					}
					remaining_budget = if cost > remaining_budget {
						usize(0)
					} else {
						remaining_budget - cost
					}
				} else {
					snippet_policy := match policy.kind {
						.bytes { TruncationPolicy{ kind: .bytes, limit: remaining_budget } }
						.tokens { TruncationPolicy{ kind: .tokens, limit: remaining_budget } }
					}
					snippet := truncate_text(&item.text, snippet_policy)
					if snippet.len == 0 {
						omitted_text_items++
					} else {
						out << models.FunctionCallOutputContentItem{
							kind: .input_text
							text: snippet
						}
					}
					remaining_budget = 0
				}
			}
			.input_image {
				out << models.FunctionCallOutputContentItem{
					kind:      .input_image
					image_url: item.image_url.clone()
					detail:    item.detail
				}
			}
			.input_audio {
				token_cost := estimate_audio_token_count(&item.audio_url)
				cost := match policy.kind {
					.bytes { approx_bytes_for_tokens(token_cost) }
					.tokens { token_cost }
				}
				if cost <= remaining_budget {
					out << models.FunctionCallOutputContentItem{
						kind:      .input_audio
						audio_url: item.audio_url.clone()
					}
					remaining_budget = if cost > remaining_budget {
						usize(0)
					} else {
						remaining_budget - cost
					}
				} else {
					omitted_audio_items++
				}
			}
			.encrypted_content {
				out << models.FunctionCallOutputContentItem{
					kind:              .encrypted_content
					encrypted_content: item.encrypted_content.clone()
				}
			}
		}
	}

	if omitted_text_items > 0 {
		out << models.FunctionCallOutputContentItem{
			kind: .input_text
			text: '[omitted ${omitted_text_items} text items ...]'
		}
	}
	if omitted_audio_items > 0 {
		out << models.FunctionCallOutputContentItem{
			kind: .input_text
			text: '[omitted ${omitted_audio_items} audio items ...]'
		}
	}

	return out
}

pub fn approx_tokens_from_byte_count_i64(bytes i64) i64 {
	if bytes <= 0 {
		return 0
	}

	byte_count := if u64(bytes) > u64(~usize(0)) { ~usize(0) } else { usize(bytes) }
	tokens := approx_tokens_from_byte_count(byte_count)
	return if tokens > u64(max_i64) { max_i64 } else { i64(tokens) }
}
