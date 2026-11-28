module token_data

import base64
import chrono
import codex_protocol.auth
import serde_json

pub struct TokenData {
pub mut:
	// Flat info parsed from the JWT in auth.json.
	id_token IdTokenInfo
	// This is a JWT.
	access_token  string
	refresh_token string
	account_id    ?string
}

// Flat subset of useful claims in id_token from auth.json.
pub struct IdTokenInfo {
pub mut:
	email ?string
	// The ChatGPT subscription plan type
	// (e.g., "free", "plus", "pro", "business", "enterprise", "edu").
	// (Note: values may vary by backend.)
	chatgpt_plan_type ?auth.PlanType
	// ChatGPT user identifier associated with the token, if present.
	chatgpt_user_id ?string
	// Organization/workspace identifier associated with the token, if present.
	chatgpt_account_id ?string
	// Whether the selected ChatGPT workspace must route through the FedRAMP edge.
	chatgpt_account_is_fedramp bool
	raw_jwt                    string
}

pub fn (info &IdTokenInfo) get_chatgpt_plan_type() ?string {
	if plan := info.chatgpt_plan_type {
		return match plan {
			auth.KnownPlan { plan.display_name().clone() }
			auth.UnknownPlan { plan.value.clone() }
		}
	}
	return none
}

pub fn (info &IdTokenInfo) get_chatgpt_plan_type_raw() ?string {
	if plan := info.chatgpt_plan_type {
		return match plan {
			auth.KnownPlan { plan.raw_value().clone() }
			auth.UnknownPlan { plan.value.clone() }
		}
	}
	return none
}

pub fn (info &IdTokenInfo) is_workspace_account() bool {
	if plan := info.chatgpt_plan_type {
		if plan is auth.KnownPlan {
			return plan.is_workspace_account()
		}
	}
	return false
}

pub fn (info &IdTokenInfo) is_fedramp_account() bool {
	return info.chatgpt_account_is_fedramp
}

struct IdClaims {
mut:
	email   ?string
	profile ?ProfileClaims
	auth    ?AuthClaims
}

struct ProfileClaims {
mut:
	email ?string
}

struct AuthClaims {
mut:
	chatgpt_plan_type          ?auth.PlanType
	chatgpt_user_id            ?string
	user_id                    ?string
	chatgpt_account_id         ?string
	chatgpt_account_is_fedramp bool
}

struct StandardJwtClaims {
mut:
	exp ?i64
}

struct AccountUserClaims {
mut:
	auth ?AccountUserAuthClaims
}

struct AccountUserAuthClaims {
mut:
	chatgpt_account_user_id ?string
	chatgpt_account_id      ?string
}

// A tagged error retains the source's InvalidFormat, Base64, and Json variants.
pub enum IdTokenInfoErrorKind {
	invalid_format
	base64
	json
}

pub struct IdTokenInfoError {
pub:
	kind  IdTokenInfoErrorKind
	cause IError = error('')
}

pub fn (err &IdTokenInfoError) msg() string {
	if err.kind == .invalid_format {
		return 'invalid ID token format'
	}
	return err.cause.msg()
}

pub fn (err &IdTokenInfoError) code() int {
	return 0
}

pub fn (err &IdTokenInfoError) str() string {
	return err.msg()
}

fn decode_jwt_payload[T](jwt &string, deserialize fn (&serde_json.RawJsonValue) !T) !T {
	// JWT format: header.payload.signature
	parts := jwt.split('.')
	if parts.len < 3 || parts[0].len == 0 || parts[1].len == 0 || parts[2].len == 0 {
		return IdTokenInfoError{ kind: .invalid_format }
	}
	payload_bytes := base64.url_safe_no_pad.decode(&parts[1]) or {
		return IdTokenInfoError{ kind: .base64, cause: err }
	}
	payload := payload_bytes.bytestr()
	value := serde_json.raw_json_value(&payload) or {
		return IdTokenInfoError{ kind: .json, cause: err }
	}
	return deserialize(&value) or {
		return IdTokenInfoError{ kind: .json, cause: err }
	}
}

// V cannot nest Result and Option returns. This wrapper retains both success
// states (a timestamp or None) independently of a malformed-token error.
pub struct JwtExpiration {
pub:
	value ?chrono.DateTimeUtc
}

pub fn parse_jwt_expiration(jwt &string) !JwtExpiration {
	claims := decode_jwt_payload[StandardJwtClaims](jwt, deserialize_standard_jwt_claims)!
	if exp := claims.exp {
		return JwtExpiration{ value: chrono.DateTimeUtc.from_timestamp(exp, 0) }
	}
	return JwtExpiration{}
}

// The owned optional membership remains distinct from Result's error state.
pub struct ChatgptAccountUserId {
pub:
	value ?string
}

const unicode_whitespace = '\u0009\u000a\u000b\u000c\u000d\u0020\u0085\u00a0\u1680\u2000\u2001\u2002\u2003\u2004\u2005\u2006\u2007\u2008\u2009\u200a\u2028\u2029\u202f\u205f\u3000'

// Keep membership parsing separate from ordinary auth claims: a malformed optional
// membership must disable local verification without breaking an otherwise valid login.
// Both paths share decode_jwt_payload for the JWT envelope.
pub fn parse_chatgpt_account_user_id(jwt &string, account_id &string) !ChatgptAccountUserId {
	if account_id.len == 0 || account_id.trim(unicode_whitespace) != *account_id {
		return ChatgptAccountUserId{}
	}
	if jwt.split('.').len != 3 {
		return IdTokenInfoError{ kind: .invalid_format }
	}
	claims := decode_jwt_payload[AccountUserClaims](jwt, deserialize_account_user_claims)!
	if claim := claims.auth {
		if claim_account := claim.chatgpt_account_id {
			if claim_account != *account_id {
				return ChatgptAccountUserId{}
			}
		} else {
			return ChatgptAccountUserId{}
		}
		if id := claim.chatgpt_account_user_id {
			if id.len > 0 && id.trim(unicode_whitespace) == id {
				return ChatgptAccountUserId{ value: id }
			}
		}
	}
	return ChatgptAccountUserId{}
}

pub fn parse_chatgpt_jwt_claims(jwt &string) !IdTokenInfo {
	claims := decode_jwt_payload[IdClaims](jwt, deserialize_id_claims)!
	// Move the complete Option before applying its fallback. Rewrapping an owned
	// if-guard binding makes V free that binding before the Option escapes.
	mut email := claims.email
	if email == none {
		if profile := claims.profile {
			email = profile.email
		}
	}
	if claim := claims.auth {
		mut user_id := claim.chatgpt_user_id
		if user_id == none {
			user_id = claim.user_id
		}
		return IdTokenInfo{
			email:                      email
			raw_jwt:                    jwt.clone()
			chatgpt_plan_type:          claim.chatgpt_plan_type
			chatgpt_user_id:            user_id
			chatgpt_account_id:         claim.chatgpt_account_id
			chatgpt_account_is_fedramp: claim.chatgpt_account_is_fedramp
		}
	}
	return IdTokenInfo{ email: email, raw_jwt: jwt.clone() }
}

fn deserialize_id_token(value &serde_json.RawJsonValue) !IdTokenInfo {
	jwt := deserialize_string(value)!
	// serde::de::Error::custom turns the token error into the surrounding
	// deserializer's error type, while keeping its Display message.
	return parse_chatgpt_jwt_claims(&jwt) or { return error(err.msg()) }
}

fn serialize_id_token(info &IdTokenInfo) !string {
	return serialize_string(&info.raw_jwt)
}
