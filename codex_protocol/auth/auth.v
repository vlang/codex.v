module auth

import encoding.utf8
import serde_json

// Authentication mode for OpenAI-backed providers.
pub enum AuthMode {
	// OpenAI API key provided by the caller and stored by Codex.
	api_key
	// ChatGPT OAuth managed by Codex (tokens persisted and refreshed by Codex).
	chatgpt
	// ChatGPT auth tokens supplied by an external host application.
	chatgpt_auth_tokens
	// Codex backend auth supplied as request headers.
	headers
	// Programmatic Codex auth backed by a registered Agent Identity.
	agent_identity
	// Programmatic Codex auth backed by a personal access token.
	personal_access_token
	// Amazon Bedrock bearer token managed by Codex.
	bedrock_api_key
	// Amazon Bedrock AWS access keys managed by Codex.
	bedrock_access_keys
}

// Returns whether this mode represents an authenticated human ChatGPT account.
pub fn (mode AuthMode) has_chatgpt_account() bool {
	return match mode {
		.chatgpt, .chatgpt_auth_tokens, .personal_access_token { true }
		.api_key, .headers, .agent_identity, .bedrock_api_key, .bedrock_access_keys { false }
	}
}

// Returns whether this mode is backed by Codex services rather than a direct model API.
pub fn (mode AuthMode) uses_codex_backend() bool {
	return match mode {
		.chatgpt, .chatgpt_auth_tokens, .headers, .agent_identity, .personal_access_token { true }
		.api_key, .bedrock_api_key, .bedrock_access_keys { false }
	}
}

pub type PlanType = KnownPlan | UnknownPlan

// Rust's Unknown(String) variant needs a named payload in a V sum type.
pub struct UnknownPlan {
pub:
	value string
}

pub fn PlanType.from_raw_value(raw &string) PlanType {
	lower := raw.to_lower_ascii()
	if known := known_plan_from_raw_value(&lower) {
		return known
	}
	return UnknownPlan{ value: raw.clone() }
}

pub enum KnownPlan {
	free
	go
	plus
	pro
	pro_lite
	team
	self_serve_business_pro_lite
	self_serve_business_usage_based
	business
	ent26
	enterprise_cbp_automation
	enterprise_cbp_usage_based
	enterprise
	edu
	edu_plus
	edu_pro
}

pub fn (plan KnownPlan) display_name() string {
	return match plan {
		.free { 'Free' }
		.go { 'Go' }
		.plus { 'Plus' }
		.pro { 'Pro' }
		.pro_lite { 'Pro Lite' }
		.team { 'Team' }
		.self_serve_business_pro_lite { 'Self Serve Business ProLite' }
		.self_serve_business_usage_based { 'Self Serve Business Usage Based' }
		.business { 'Business' }
		.ent26 { 'Enterprise' }
		.enterprise_cbp_automation { 'Enterprise (Automation)' }
		.enterprise_cbp_usage_based { 'Enterprise CBP Usage Based' }
		.enterprise { 'Enterprise' }
		.edu { 'Edu' }
		.edu_plus { 'Edu Plus' }
		.edu_pro { 'Edu Pro' }
	}
}

pub fn (plan KnownPlan) raw_value() string {
	return match plan {
		.free { 'free' }
		.go { 'go' }
		.plus { 'plus' }
		.pro { 'pro' }
		.pro_lite { 'prolite' }
		.team { 'team' }
		.self_serve_business_pro_lite { 'self_serve_business_prolite' }
		.self_serve_business_usage_based { 'self_serve_business_usage_based' }
		.business { 'business' }
		.ent26 { 'ent26' }
		.enterprise_cbp_automation { 'enterprise_cbp_automation' }
		.enterprise_cbp_usage_based { 'enterprise_cbp_usage_based' }
		.enterprise { 'enterprise' }
		.edu { 'edu' }
		.edu_plus { 'edu_plus' }
		.edu_pro { 'edu_pro' }
	}
}

pub fn (plan KnownPlan) is_workspace_account() bool {
	return match plan {
		.team, .self_serve_business_pro_lite, .self_serve_business_usage_based, .business,
		.ent26, .enterprise_cbp_automation, .enterprise_cbp_usage_based, .enterprise, .edu,
		.edu_plus, .edu_pro {
			true
		}
		.free, .go, .plus, .pro, .pro_lite { false }
	}
}

pub struct RefreshTokenFailedError {
pub:
	reason  RefreshTokenFailedReason
	message string
}

pub fn RefreshTokenFailedError.new(reason RefreshTokenFailedReason, message string) RefreshTokenFailedError {
	return RefreshTokenFailedError{ reason: reason, message: message }
}

pub enum RefreshTokenFailedReason {
	expired
	exhausted
	revoked
	other
}

// Explicit equivalents of the source's serde, strum and Clone derives follow.
// V does not generate Rust's wire-name aliases from its enum spelling.
fn known_plan_from_raw_value(raw &string) ?KnownPlan {
	return match *raw {
		'free' { KnownPlan.free }
		'go' { KnownPlan.go }
		'plus' { KnownPlan.plus }
		'pro' { KnownPlan.pro }
		'prolite' { KnownPlan.pro_lite }
		'team' { KnownPlan.team }
		'self_serve_business_prolite' { KnownPlan.self_serve_business_pro_lite }
		'self_serve_business_usage_based' { KnownPlan.self_serve_business_usage_based }
		'business' { KnownPlan.business }
		'ent26' { KnownPlan.ent26 }
		'enterprise_cbp_automation' { KnownPlan.enterprise_cbp_automation }
		'enterprise_cbp_usage_based' { KnownPlan.enterprise_cbp_usage_based }
		'enterprise', 'hc' { KnownPlan.enterprise }
		'education', 'edu' { KnownPlan.edu }
		'edu_plus' { KnownPlan.edu_plus }
		'edu_pro' { KnownPlan.edu_pro }
		else { none }
	}
}

pub fn deserialize_plan_type(text &string) !PlanType {
	value := serde_json.raw_json_value(text)!
	raw := deserialize_unit_variant(&value) or {
		return error('data did not match any variant of untagged enum PlanType')
	}
	// Serde's untagged enum uses case-sensitive KnownPlan names. Its fallback
	// retains unknown strings verbatim, unlike from_raw_value's ASCII folding.
	if known := known_plan_from_raw_value(&raw) {
		return known
	}
	if value.text[0] != `"` {
		// The fallback is Unknown(String), not an unknown externally tagged map.
		return error('data did not match any variant of untagged enum PlanType')
	}
	return UnknownPlan{ value: raw }
}

pub fn deserialize_known_plan(text &string) !KnownPlan {
	value := serde_json.raw_json_value(text)!
	raw := deserialize_unit_variant(&value)!
	return known_plan_from_raw_value(&raw) or { return error('unknown plan: ${raw}') }
}

// Serde's unit enums accept either a string or a single-entry externally tagged
// map with a null payload. Preserve duplicate map entries when checking arity.
// The untagged PlanType derive can select its Known variant from either form.
fn deserialize_unit_variant(value &serde_json.RawJsonValue) !string {
	if value.text.len > 0 && value.text[0] == `"` {
		raw := value.string_owned()!
		if !utf8.validate(raw.str, raw.len) {
			return error('invalid unicode code point')
		}
		return raw
	}
	fields := value.object_fields()!
	if fields.len != 1 {
		return error('expected map with a single key')
	}
	field := &fields[0]
	if !utf8.validate(field.name.str, field.name.len) {
		return error('invalid unicode code point')
	}
	if field.value.text != 'null' {
		return error('invalid type: ${field.value.unexpected()}, expected unit')
	}
	return field.name.clone()
}

pub fn (plan KnownPlan) serialize_json() !string {
	raw := plan.raw_value()
	return serde_json.quote_string(&raw)
}

pub fn (plan &PlanType) serialize_json() !string {
	match plan {
		KnownPlan { return plan.serialize_json() }
		UnknownPlan { return serde_json.quote_string(&plan.value) }
	}
}

pub fn (plan &PlanType) clone() PlanType {
	match plan {
		KnownPlan { return plan }
		UnknownPlan { return UnknownPlan{ value: plan.value.clone() } }
	}
}

pub fn (mode AuthMode) serialize_json() !string {
	raw := match mode {
		.api_key { 'apikey' }
		.chatgpt { 'chatgpt' }
		.chatgpt_auth_tokens { 'chatgptAuthTokens' }
		.headers { 'headers' }
		.agent_identity { 'agentIdentity' }
		.personal_access_token { 'personalAccessToken' }
		.bedrock_api_key { 'bedrockApiKey' }
		.bedrock_access_keys { 'bedrockAccessKeys' }
	}
	return serde_json.quote_string(&raw)
}

pub fn deserialize_auth_mode(text &string) !AuthMode {
	value := serde_json.raw_json_value(text)!
	raw := deserialize_unit_variant(&value)!
	return match raw {
		'apikey' { AuthMode.api_key }
		'chatgpt' { AuthMode.chatgpt }
		'chatgptAuthTokens' { AuthMode.chatgpt_auth_tokens }
		'headers' { AuthMode.headers }
		'agentIdentity' { AuthMode.agent_identity }
		'personalAccessToken' { AuthMode.personal_access_token }
		'bedrockApiKey' { AuthMode.bedrock_api_key }
		'bedrockAccessKeys' { AuthMode.bedrock_access_keys }
		else { return error('unknown authentication mode: ${raw}') }
	}
}

pub fn (mode AuthMode) str() string {
	// The source's strum Display uses Rust variant names unless overridden;
	// this deliberately differs from serde's lowercase names for two modes.
	return match mode {
		.api_key { 'ApiKey' }
		.chatgpt { 'Chatgpt' }
		.chatgpt_auth_tokens { 'chatgptAuthTokens' }
		.headers { 'headers' }
		.agent_identity { 'agentIdentity' }
		.personal_access_token { 'personalAccessToken' }
		.bedrock_api_key { 'bedrockApiKey' }
		.bedrock_access_keys { 'bedrockAccessKeys' }
	}
}

pub fn (err &RefreshTokenFailedError) msg() string {
	return err.message.clone()
}

// Rust's Error derive implements Display for the concrete error as well as
// through the error trait; V needs a separate concrete string representation.
pub fn (err &RefreshTokenFailedError) str() string {
	return err.message.clone()
}

pub fn (err &RefreshTokenFailedError) code() int {
	return 0
}

pub fn (err &RefreshTokenFailedError) clone() RefreshTokenFailedError {
	return RefreshTokenFailedError{ reason: err.reason, message: err.message.clone() }
}
