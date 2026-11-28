module codex_login

import base64
import crypto.sha256

fn test_pkce_uses_64_random_bytes_and_s256_challenge() {
	codes := generate_pkce()
	assert codes.code_verifier.len == 86
	assert codes.code_challenge.len == 43
	verifier_bytes := base64.url_safe_no_pad.decode(&codes.code_verifier)!
	assert verifier_bytes.len == 64
	digest := sha256.sum256(codes.code_verifier.bytes())
	assert codes.code_challenge == base64.url_safe_no_pad.encode(&digest)
	second := generate_pkce()
	assert codes.code_verifier != second.code_verifier
}

fn test_pkce_clone_preserves_owned_verifier_and_challenge() {
	codes := generate_pkce()
	first := codes.clone()
	second := codes.clone()
	assert first == codes
	assert second == codes
}
