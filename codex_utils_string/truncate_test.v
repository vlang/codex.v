module codex_utils_string

struct SplitStringResult {
	removed usize
	before  string
	after   string
}

fn split_result(s &string, beginning_bytes usize, end_bytes usize) SplitStringResult {
	removed, before, after := split_string(s, beginning_bytes, end_bytes)
	return SplitStringResult{removed, before, after}
}

fn test_split_string_works() {
	first := 'hello world'
	assert split_result(&first, /*beginning_bytes*/
		5, /*end_bytes*/
		5) == SplitStringResult{1, 'hello', 'world'}
	second := 'abc'
	assert split_result(&second, /*beginning_bytes*/
		0, /*end_bytes*/
		0) == SplitStringResult{3, '', ''}
}

fn test_split_string_handles_empty_string() {
	empty := ''
	assert split_result(&empty, /*beginning_bytes*/
		4, /*end_bytes*/
		4) == SplitStringResult{0, '', ''}
}

fn test_split_string_only_keeps_prefix_when_tail_budget_is_zero() {
	input := 'abcdef'
	assert split_result(&input, /*beginning_bytes*/
		3, /*end_bytes*/
		0) == SplitStringResult{3, 'abc', ''}
}

fn test_split_string_only_keeps_suffix_when_prefix_budget_is_zero() {
	input := 'abcdef'
	assert split_result(&input, /*beginning_bytes*/
		0, /*end_bytes*/
		3) == SplitStringResult{3, '', 'def'}
}

fn test_split_string_handles_overlapping_budgets_without_removal() {
	input := 'abcdef'
	assert split_result(&input, /*beginning_bytes*/
		4, /*end_bytes*/
		4) == SplitStringResult{0, 'abcd', 'ef'}
}

fn test_split_string_respects_utf8_boundaries() {
	mixed := '😀abc😀'
	assert split_result(&mixed, /*beginning_bytes*/
		5, /*end_bytes*/
		5) == SplitStringResult{1, '😀a', 'c😀'}
	input := '😀😀😀😀😀'
	assert split_result(&input, /*beginning_bytes*/
		1, /*end_bytes*/
		1) == SplitStringResult{5, '', ''}
	assert split_result(&input, /*beginning_bytes*/
		7, /*end_bytes*/
		7) == SplitStringResult{3, '😀', '😀'}
	assert split_result(&input, /*beginning_bytes*/
		8, /*end_bytes*/
		8) == SplitStringResult{1, '😀😀', '😀😀'}
}

fn test_truncate_with_token_budget_returns_original_when_under_limit() {
	s := 'short output'
	limit := usize(100)
	out, original := truncate_middle_with_token_budget(&s, limit)
	assert out == s
	assert original == none
}

fn test_truncate_with_token_budget_reports_truncation_at_zero_limit() {
	s := 'abcdef'
	out, original := truncate_middle_with_token_budget(&s, /*max_tokens*/
		0)
	assert out == '…2 tokens truncated…'
	assert original or { panic('expected token count') } == 2
}

fn test_truncate_middle_tokens_handles_utf8_content() {
	s := '😀😀😀😀😀😀😀😀😀😀\nsecond line with text\n'
	out, tokens := truncate_middle_with_token_budget(&s, /*max_tokens*/
		8)
	assert out == '😀😀😀😀…8 tokens truncated… line with text\n'
	assert tokens or { panic('expected token count') } == 16
}

fn test_truncate_middle_bytes_handles_utf8_content() {
	s := '😀😀😀😀😀😀😀😀😀😀\nsecond line with text\n'
	out := truncate_middle_chars(&s, /*max_bytes*/
		20)
	assert out == '😀😀…21 chars truncated…with text\n'
}

fn test_token_conversions_saturate_at_machine_limits() {
	maximum := ~usize(0)
	assert approx_bytes_for_tokens(0) == 0
	assert approx_bytes_for_tokens(7) == 28
	assert approx_bytes_for_tokens(maximum / 4) == maximum - 3
	assert approx_bytes_for_tokens(maximum / 4 + 1) == maximum
	assert approx_bytes_for_tokens(maximum) == maximum
	assert approx_tokens_from_byte_count(0) == 0
	assert approx_tokens_from_byte_count(1) == 1
	assert approx_tokens_from_byte_count(4) == 1
	assert approx_tokens_from_byte_count(5) == 2
	$if x64 || arm64 {
		assert approx_tokens_from_byte_count(maximum) == (~u64(0)) / 4
	} $else {
		assert approx_tokens_from_byte_count(maximum) == (u64(maximum) + 3) / 4
	}
	for length in 0 .. 20 {
		text := 'a'.repeat(length)
		assert approx_token_count(&text) == usize((length + 3) / 4)
	}
}

fn test_truncation_preserves_empty_and_noop_results() {
	empty := ''
	out, count := truncate_middle_with_token_budget(&empty, 0)
	assert out == ''
	assert count == none
	input := 'abc'
	assert truncate_middle_chars(&input, 0) == '…3 chars truncated…'
	assert truncate_middle_chars(&input, 3) == 'abc'
	assert truncate_middle_chars(&input, ~usize(0)) == 'abc'
	large_out, large_count := truncate_middle_with_token_budget(&input, ~usize(0))
	assert large_out == 'abc'
	assert large_count == none
}

fn test_borrowed_truncation_reuses_heap_input_and_preserves_outputs() {
	$if ownership ? {
		input := '😀😀😀😀😀😀😀😀😀😀\nsecond line with text\n'.to_owned()
		first := truncate_middle_chars(&input, 20)
		for _ in 0 .. 3 {
			assert truncate_middle_chars(&input, 20) == first
			out, count := truncate_middle_with_token_budget(&input, 8)
			assert out == '😀😀😀😀…8 tokens truncated… line with text\n'
			assert count or { panic('expected token count') } == 16
			assert approx_token_count(&input) == 16
		}
		assert input == '😀😀😀😀😀😀😀😀😀😀\nsecond line with text\n'
		assert first == '😀😀…21 chars truncated…with text\n'
	}
}
