module auth

fn test_access_token_classification_borrows_original_owner() {
	mut token := 'at-dynamically-owned-token'
	$if ownership ? {
		token = token.to_owned()
	}
	first := classify_codex_access_token(&token)
	second := classify_codex_access_token(&token)
	assert first.kind == .personal_access_token
	assert second.kind == .personal_access_token
	assert first.value == &token
	assert second.value == &token
	assert *first.value == token
	assert *second.value == token
	assert token == 'at-dynamically-owned-token'
}

fn test_error_message_borrows_input_and_returns_owned_text() {
	for original in ['{"error":{"message":"server failure"}}', '{"error":{"message":7}}',
		'{"error":null}', 'malformed JSON', ''] {
		mut input := original.clone()
		$if ownership ? {
			input = original.to_owned()
		}
		first := try_parse_error_message(&input)
		second := try_parse_error_message(&input)
		expected := if original == '{"error":{"message":"server failure"}}' {
			'server failure'
		} else if original.len == 0 {
			'Unknown error'
		} else {
			original.clone()
		}
		assert first == expected
		assert second == expected
		assert input == original
	}
}
