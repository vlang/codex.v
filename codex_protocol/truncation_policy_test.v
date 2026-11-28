module codex_protocol

fn test_truncation_policy_converts_large_budgets_without_wrapping() {
	maximum := ~usize(0)
	tokens := TruncationPolicy{ kind: .tokens, limit: maximum }
	assert tokens.token_budget() == maximum
	assert tokens.byte_budget() == maximum
	bytes := TruncationPolicy{ kind: .bytes, limit: maximum }
	assert bytes.byte_budget() == maximum
	$if x64 || arm64 {
		assert bytes.token_budget() == maximum / 4
	} $else {
		assert bytes.token_budget() == usize((u64(maximum) + 3) / 4)
	}
}

fn test_truncation_policy_rounds_byte_counts_up_to_whole_tokens() {
	for count in 0 .. 10 {
		bytes := TruncationPolicy{ kind: .bytes, limit: usize(count) }
		assert bytes.token_budget() == usize((count + 3) / 4)
		assert bytes.byte_budget() == usize(count)
	}
}
