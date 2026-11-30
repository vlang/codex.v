module request_user_input

// Translated from protocol/src/request_user_input.rs at Codex
// 8e694e955ae02ca737230a5468c55d5847074072. Runtime derives are expanded in
// derive.v and the codec files. JsonSchema/TS generators are separate
// dependencies; their field renames are preserved by these runtime types.
pub struct RequestUserInputQuestionOption {
pub mut:
	label       string
	description string
}

pub struct RequestUserInputQuestion {
pub mut:
	id       string
	header   string
	question string
	// serde(rename = "isOther", default)
	is_other bool
	// serde(rename = "isSecret", default)
	is_secret bool
	// serde(skip_serializing_if = "Option::is_none")
	options ?[]RequestUserInputQuestionOption
}

pub struct RequestUserInputArgs {
pub mut:
	questions []RequestUserInputQuestion
	// serde(rename = "isBlocking")
	is_blocking bool
	// @deprecated Use `isBlocking` to decide whether the request should block.
	// serde(rename = "autoResolutionMs", skip_serializing_if = "Option::is_none")
	auto_resolution_ms ?u64
}

pub struct RequestUserInputAnswer {
pub mut:
	answers []string
}

pub struct RequestUserInputResponse {
pub mut:
	answers map[string]RequestUserInputAnswer
}

pub struct RequestUserInputEvent {
pub mut:
	// Responses API call id for the associated tool call, if available.
	call_id string
	// Turn ID that this request belongs to.
	// Uses `#[serde(default)]` for backwards compatibility.
	turn_id   string
	questions []RequestUserInputQuestion
	// serde(rename = "isBlocking")
	is_blocking bool
	// @deprecated Use `isBlocking` to decide whether the request should block.
	// serde(rename = "autoResolutionMs", skip_serializing_if = "Option::is_none")
	auto_resolution_ms ?u64
}

// Source's private Deserialize adapter makes missing/null isBlocking true only
// for the event. RequestUserInputArgs still requires a non-null boolean.
struct WireRequestUserInputEvent {
	call_id            string
	turn_id            string
	questions          []RequestUserInputQuestion
	is_blocking        ?bool
	auto_resolution_ms ?u64
}
