module auth

// Translated from login/src/auth/access_token.rs at Codex 8e694e955ae02ca737230a5468c55d5847074072.
const personal_access_token_prefix = 'at-'

enum CodexAccessTokenKind {
	personal_access_token
	agent_identity_jwt
}

// The Rust variants hold &'a str. The tag and pointer retain that shared borrow;
// the caller owns the token for the entire lifetime of this view.
struct CodexAccessToken {
	kind  CodexAccessTokenKind
	value &string
}

fn classify_codex_access_token(access_token &string) CodexAccessToken {
	if access_token.starts_with(personal_access_token_prefix) {
		return CodexAccessToken{ kind: .personal_access_token, value: access_token }
	} else {
		return CodexAccessToken{ kind: .agent_identity_jwt, value: access_token }
	}
}
