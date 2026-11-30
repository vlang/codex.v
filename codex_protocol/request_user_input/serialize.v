module request_user_input

import serde_json

// Explicit serde_derive Serialize expansions keep declaration order and the
// source's camelCase exceptions. Only the annotated Option fields are omitted.
pub fn (value &RequestUserInputQuestionOption) serialize_json() !string {
	return '{"label":${serde_json.quote_string(&value.label)},"description":${serde_json.quote_string(&value.description)}}'
}

pub fn (value &RequestUserInputQuestion) serialize_json() !string {
	mut result := '{"id":${serde_json.quote_string(&value.id)},"header":${serde_json.quote_string(&value.header)},"question":${serde_json.quote_string(&value.question)},"isOther":${value.is_other},"isSecret":${value.is_secret}'
	if options := value.options {
		mut entries := []string{cap: options.len}
		for index in 0 .. options.len { entries << options[index].serialize_json()! }
		result += ',"options":[' + entries.join(',') + ']'
	}
	return result + '}'
}

pub fn (value &RequestUserInputArgs) serialize_json() !string {
	questions := serialize_questions(&value.questions)!
	mut result := '{"questions":${questions},"isBlocking":${value.is_blocking}'
	if milliseconds := value.auto_resolution_ms { result += ',"autoResolutionMs":${milliseconds}' }
	return result + '}'
}

pub fn (value &RequestUserInputAnswer) serialize_json() !string {
	mut answers := []string{cap: value.answers.len}
	for index in 0 .. value.answers.len {
		answers << serde_json.quote_string(&value.answers[index])
	}
	return '{"answers":[' + answers.join(',') + ']}'
}

pub fn (value &RequestUserInputResponse) serialize_json() !string {
	// HashMap's source iteration order is unspecified; do not sort its keys.
	mut answers := []string{cap: value.answers.len}
	for key, answer in value.answers {
		answers << serde_json.quote_string(&key) + ':' + answer.serialize_json()!
	}
	return '{"answers":{' + answers.join(',') + '}}'
}

pub fn (value &RequestUserInputEvent) serialize_json() !string {
	questions := serialize_questions(&value.questions)!
	mut result := '{"call_id":${serde_json.quote_string(&value.call_id)},"turn_id":${serde_json.quote_string(&value.turn_id)},"questions":${questions},"isBlocking":${value.is_blocking}'
	if milliseconds := value.auto_resolution_ms { result += ',"autoResolutionMs":${milliseconds}' }
	return result + '}'
}

fn serialize_questions(questions &[]RequestUserInputQuestion) !string {
	mut values := []string{cap: questions.len}
	for index in 0 .. questions.len { values << (*questions)[index].serialize_json()! }
	return '[' + values.join(',') + ']'
}

pub fn (value &RequestUserInputQuestionOption) to_json() string {
	return value.serialize_json() or { panic(err) }
}

pub fn (value &RequestUserInputQuestion) to_json() string {
	return value.serialize_json() or { panic(err) }
}

pub fn (value &RequestUserInputArgs) to_json() string {
	return value.serialize_json() or { panic(err) }
}

pub fn (value &RequestUserInputAnswer) to_json() string {
	return value.serialize_json() or { panic(err) }
}

pub fn (value &RequestUserInputResponse) to_json() string {
	return value.serialize_json() or { panic(err) }
}

pub fn (value &RequestUserInputEvent) to_json() string {
	return value.serialize_json() or { panic(err) }
}
