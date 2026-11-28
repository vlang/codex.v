module codex_login

import base64
import crypto.rand
import crypto.sha256

pub struct PkceCodes {
pub mut:
	code_verifier  string
	code_challenge string
}

pub fn generate_pkce() PkceCodes {
	bytes := rand.bytes(64) or { panic('failed to generate PKCE entropy: ${err}') }
	// Verifier: URL-safe base64 without padding (43..128 chars)
	code_verifier := base64.url_safe_no_pad.encode(&bytes)
	// Challenge (S256): BASE64URL-ENCODE(SHA256(verifier)) without padding
	digest := sha256.sum256(code_verifier.bytes())
	code_challenge := base64.url_safe_no_pad.encode(&digest)
	return PkceCodes{ code_verifier: code_verifier, code_challenge: code_challenge }
}

pub fn (codes &PkceCodes) clone() PkceCodes {
	return PkceCodes{ code_verifier: codes.code_verifier.clone(), code_challenge: codes.code_challenge.clone() }
}
