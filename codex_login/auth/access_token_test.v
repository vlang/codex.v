module auth

// Translated from login/src/auth/access_token_tests.rs at the pinned Codex revision.
fn test_classifies_personal_access_tokens_by_prefix() {
	personal := 'at-example'
	personal_classification := classify_codex_access_token(&personal)
	assert personal_classification.kind == .personal_access_token
	assert *personal_classification.value == 'at-example'
	jwt := 'header.payload.signature'
	jwt_classification := classify_codex_access_token(&jwt)
	assert jwt_classification.kind == .agent_identity_jwt
	assert *jwt_classification.value == 'header.payload.signature'
}
