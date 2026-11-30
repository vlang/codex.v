module request_user_input

// Explicit source Clone/PartialEq/Eq expansions. Strings, vectors, map keys,
// and map values clone at the derive(Clone) boundary; comparisons retain
// sequence order and HashMap's order-independent key/value semantics.
pub fn (value &RequestUserInputQuestionOption) clone() RequestUserInputQuestionOption {
	return RequestUserInputQuestionOption{ label: value.label.clone(), description: value.description.clone() }
}

pub fn (value &RequestUserInputQuestion) clone() RequestUserInputQuestion {
	mut options := ?[]RequestUserInputQuestionOption(none)
	if entries := value.options {
		mut cloned := []RequestUserInputQuestionOption{cap: entries.len}
		for index in 0 .. entries.len { cloned << entries[index].clone() }
		options = cloned
	}
	return RequestUserInputQuestion{
		id:        value.id.clone()
		header:    value.header.clone()
		question:  value.question.clone()
		is_other:  value.is_other
		is_secret: value.is_secret
		options:   options
	}
}

fn clone_questions(questions &[]RequestUserInputQuestion) []RequestUserInputQuestion {
	mut cloned := []RequestUserInputQuestion{cap: questions.len}
	for index in 0 .. questions.len { cloned << (*questions)[index].clone() }
	return cloned
}

pub fn (value &RequestUserInputArgs) clone() RequestUserInputArgs {
	return RequestUserInputArgs{
		questions:          clone_questions(&value.questions)
		is_blocking:        value.is_blocking
		auto_resolution_ms: value.auto_resolution_ms
	}
}

pub fn (value &RequestUserInputAnswer) clone() RequestUserInputAnswer {
	mut answers := []string{cap: value.answers.len}
	for index in 0 .. value.answers.len { answers << value.answers[index].clone() }
	return RequestUserInputAnswer{ answers: answers }
}

pub fn (value &RequestUserInputResponse) clone() RequestUserInputResponse {
	mut answers := map[string]RequestUserInputAnswer{}
	for key, answer in value.answers { answers[key.clone()] = answer.clone() }
	return RequestUserInputResponse{ answers: answers }
}

pub fn (value &RequestUserInputEvent) clone() RequestUserInputEvent {
	return RequestUserInputEvent{
		call_id:            value.call_id.clone()
		turn_id:            value.turn_id.clone()
		questions:          clone_questions(&value.questions)
		is_blocking:        value.is_blocking
		auto_resolution_ms: value.auto_resolution_ms
	}
}

pub fn (value &RequestUserInputQuestionOption) == (other &RequestUserInputQuestionOption) bool {
	return value.label == other.label && value.description == other.description
}

pub fn (value &RequestUserInputQuestion) == (other &RequestUserInputQuestion) bool {
	if value.id != other.id || value.header != other.header || value.question != other.question
		|| value.is_other != other.is_other || value.is_secret != other.is_secret {
		return false
	}
	if options := value.options {
		if other_options := other.options { return options == other_options }
		return false
	}
	return other.options == none
}

pub fn (value &RequestUserInputArgs) == (other &RequestUserInputArgs) bool {
	return value.questions == other.questions && value.is_blocking == other.is_blocking
		&& value.auto_resolution_ms == other.auto_resolution_ms
}

pub fn (value &RequestUserInputAnswer) == (other &RequestUserInputAnswer) bool {
	return value.answers == other.answers
}

pub fn (value &RequestUserInputResponse) == (other &RequestUserInputResponse) bool {
	if value.answers.len != other.answers.len { return false }
	for key, answer in value.answers {
		if key !in other.answers || answer != other.answers[key] { return false }
	}
	return true
}

pub fn (value &RequestUserInputEvent) == (other &RequestUserInputEvent) bool {
	return value.call_id == other.call_id && value.turn_id == other.turn_id
		&& value.questions == other.questions && value.is_blocking == other.is_blocking
		&& value.auto_resolution_ms == other.auto_resolution_ms
}

// Debug delegates names, declaration order, field formatting, and errors to
// the caller's formatter. V cannot form &?[]T safely, so retain the source
// owner in this borrowed Option view. The optional u64 wrapper is Copy data.
pub struct BorrowedQuestionOptions {
pub:
	owner &RequestUserInputQuestion
}

pub struct DebugAutoResolutionMs {
pub:
	value ?u64
}

pub fn (value &RequestUserInputQuestionOption) debug_fmt[F](mut formatter F) ! {
	name := 'RequestUserInputQuestionOption'
	label_name := 'label'
	description_name := 'description'
	mut builder := formatter.debug_struct(&name)
	builder.field(&label_name, &value.label)
	builder.field(&description_name, &value.description)
	builder.finish()!
}

pub fn (value &RequestUserInputQuestion) debug_fmt[F](mut formatter F) ! {
	name := 'RequestUserInputQuestion'
	id_name := 'id'
	header_name := 'header'
	question_name := 'question'
	is_other_name := 'is_other'
	is_secret_name := 'is_secret'
	options_name := 'options'
	options := BorrowedQuestionOptions{ owner: value }
	mut builder := formatter.debug_struct(&name)
	builder.field(&id_name, &value.id)
	builder.field(&header_name, &value.header)
	builder.field(&question_name, &value.question)
	builder.field(&is_other_name, &value.is_other)
	builder.field(&is_secret_name, &value.is_secret)
	builder.field(&options_name, &options)
	builder.finish()!
}

pub fn (value &RequestUserInputArgs) debug_fmt[F](mut formatter F) ! {
	name := 'RequestUserInputArgs'
	questions_name := 'questions'
	is_blocking_name := 'is_blocking'
	auto_resolution_ms_name := 'auto_resolution_ms'
	auto_resolution_ms := DebugAutoResolutionMs{ value: value.auto_resolution_ms }
	mut builder := formatter.debug_struct(&name)
	builder.field(&questions_name, &value.questions)
	builder.field(&is_blocking_name, &value.is_blocking)
	builder.field(&auto_resolution_ms_name, &auto_resolution_ms)
	builder.finish()!
}

pub fn (value &RequestUserInputAnswer) debug_fmt[F](mut formatter F) ! {
	name := 'RequestUserInputAnswer'
	answers_name := 'answers'
	mut builder := formatter.debug_struct(&name)
	builder.field(&answers_name, &value.answers)
	builder.finish()!
}

pub fn (value &RequestUserInputResponse) debug_fmt[F](mut formatter F) ! {
	name := 'RequestUserInputResponse'
	answers_name := 'answers'
	mut builder := formatter.debug_struct(&name)
	builder.field(&answers_name, &value.answers)
	builder.finish()!
}

pub fn (value &RequestUserInputEvent) debug_fmt[F](mut formatter F) ! {
	name := 'RequestUserInputEvent'
	call_id_name := 'call_id'
	turn_id_name := 'turn_id'
	questions_name := 'questions'
	is_blocking_name := 'is_blocking'
	auto_resolution_ms_name := 'auto_resolution_ms'
	auto_resolution_ms := DebugAutoResolutionMs{ value: value.auto_resolution_ms }
	mut builder := formatter.debug_struct(&name)
	builder.field(&call_id_name, &value.call_id)
	builder.field(&turn_id_name, &value.turn_id)
	builder.field(&questions_name, &value.questions)
	builder.field(&is_blocking_name, &value.is_blocking)
	builder.field(&auto_resolution_ms_name, &auto_resolution_ms)
	builder.finish()!
}
