module auth

// Translated from the inline tests in login/src/auth/util.rs.
fn test_try_parse_error_message_extracts_openai_error_message() {
	text := '{
  "error": {
    "message": "Your refresh token has already been used to generate a new access token. Please try signing in again.",
    "type": "invalid_request_error",
    "param": null,
    "code": "refresh_token_reused"
  }
}'
	message := try_parse_error_message(&text)
	assert message == 'Your refresh token has already been used to generate a new access token. Please try signing in again.'
}

fn test_try_parse_error_message_falls_back_to_raw_text() {
	text := '{"message": "test"}'
	message := try_parse_error_message(&text)
	assert message == '{"message": "test"}'
}
