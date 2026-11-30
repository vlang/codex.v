module request_user_input

import serde_json
import std_iter

// Explicit serde_derive 1.0.228 struct visitors. Known duplicates fail, unknown
// values are IgnoredAny, missing-map defaults follow the field attributes, and
// sequence elements retain their distinct required/default behavior. The shared
// raw adapter validates full JSON syntax before visits; its error-priority and
// nested-position limitations remain at that shared dependency boundary.

pub fn RequestUserInputQuestionOption.deserialize_json(text &string) !RequestUserInputQuestionOption {
	return deserialize_question_option(raw_input(text)!)
}

pub fn RequestUserInputQuestionOption.deserialize_value(value serde_json.Value) !RequestUserInputQuestionOption {
	return deserialize_question_option(FieldValue(value))
}

fn deserialize_question_option(value FieldValue) !RequestUserInputQuestionOption {
	name := 'RequestUserInputQuestionOption'
	expected := 'struct RequestUserInputQuestionOption'
	input := struct_input(value, &expected)!
	if input.is_sequence {
		actual := input.sequence.len
		from_text := input.from_text
		mut iter := std_iter.owned_array(input.sequence).into_iter()
		item_0 := iter.next() or { return invalid_length(0, &name, 2) }
		label := field_string(item_0)!
		item_1 := iter.next() or { return invalid_length(1, &name, 2) }
		description := field_string(item_1)!
		finish_sequence(from_text, actual, 2)!
		return RequestUserInputQuestionOption{ label: label, description: description }
	}
	mut label := ''
	mut label_seen := false
	mut description := ''
	mut description_seen := false
	mut iter := std_iter.owned_array(input.fields).into_iter()
	for {
		entry := iter.next() or { break }
		match entry.name {
			'label' {
				if label_seen { return error('duplicate field `label`') }
				label = field_string(entry.value)!
				label_seen = true
			}
			'description' {
				if description_seen { return error('duplicate field `description`') }
				description = field_string(entry.value)!
				description_seen = true
			}
			else {}
		}
	}
	if !label_seen { return error('missing field `label`') }
	if !description_seen { return error('missing field `description`') }
	return RequestUserInputQuestionOption{ label: label, description: description }
}

pub fn RequestUserInputQuestion.deserialize_json(text &string) !RequestUserInputQuestion {
	return deserialize_question(raw_input(text)!)
}

pub fn RequestUserInputQuestion.deserialize_value(value serde_json.Value) !RequestUserInputQuestion {
	return deserialize_question(FieldValue(value))
}

fn deserialize_question(value FieldValue) !RequestUserInputQuestion {
	name := 'RequestUserInputQuestion'
	expected := 'struct RequestUserInputQuestion'
	input := struct_input(value, &expected)!
	if input.is_sequence {
		actual := input.sequence.len
		from_text := input.from_text
		mut iter := std_iter.owned_array(input.sequence).into_iter()
		item_0 := iter.next() or { return invalid_length(0, &name, 6) }
		id := field_string(item_0)!
		item_1 := iter.next() or { return invalid_length(1, &name, 6) }
		header := field_string(item_1)!
		item_2 := iter.next() or { return invalid_length(2, &name, 6) }
		question := field_string(item_2)!
		is_other := if item := iter.next() { field_bool(item)! } else { false }
		is_secret := if item := iter.next() { field_bool(item)! } else { false }
		item_5 := iter.next() or { return invalid_length(5, &name, 6) }
		options := field_options(item_5)!.value
		finish_sequence(from_text, actual, 6)!
		return RequestUserInputQuestion{ id: id, header: header, question: question, is_other: is_other, is_secret: is_secret, options: options }
	}
	mut id := ''
	mut id_seen := false
	mut header := ''
	mut header_seen := false
	mut question := ''
	mut question_seen := false
	mut is_other := false
	mut is_other_seen := false
	mut is_secret := false
	mut is_secret_seen := false
	mut options := ?[]RequestUserInputQuestionOption(none)
	mut options_seen := false
	mut iter := std_iter.owned_array(input.fields).into_iter()
	for {
		entry := iter.next() or { break }
		match entry.name {
			'id' {
				if id_seen { return error('duplicate field `id`') }
				id = field_string(entry.value)!
				id_seen = true
			}
			'header' {
				if header_seen { return error('duplicate field `header`') }
				header = field_string(entry.value)!
				header_seen = true
			}
			'question' {
				if question_seen { return error('duplicate field `question`') }
				question = field_string(entry.value)!
				question_seen = true
			}
			'isOther' {
				if is_other_seen { return error('duplicate field `isOther`') }
				is_other = field_bool(entry.value)!
				is_other_seen = true
			}
			'isSecret' {
				if is_secret_seen { return error('duplicate field `isSecret`') }
				is_secret = field_bool(entry.value)!
				is_secret_seen = true
			}
			'options' {
				if options_seen { return error('duplicate field `options`') }
				options = field_options(entry.value)!.value
				options_seen = true
			}
			else {}
		}
	}
	if !id_seen { return error('missing field `id`') }
	if !header_seen { return error('missing field `header`') }
	if !question_seen { return error('missing field `question`') }
	return RequestUserInputQuestion{ id: id, header: header, question: question, is_other: is_other, is_secret: is_secret, options: options }
}

pub fn RequestUserInputArgs.deserialize_json(text &string) !RequestUserInputArgs {
	return deserialize_args(raw_input(text)!)
}

pub fn RequestUserInputArgs.deserialize_value(value serde_json.Value) !RequestUserInputArgs {
	return deserialize_args(FieldValue(value))
}

fn deserialize_args(value FieldValue) !RequestUserInputArgs {
	name := 'RequestUserInputArgs'
	expected := 'struct RequestUserInputArgs'
	input := struct_input(value, &expected)!
	if input.is_sequence {
		actual := input.sequence.len
		from_text := input.from_text
		mut iter := std_iter.owned_array(input.sequence).into_iter()
		item_0 := iter.next() or { return invalid_length(0, &name, 3) }
		questions := field_questions(item_0)!
		item_1 := iter.next() or { return invalid_length(1, &name, 3) }
		is_blocking := field_bool(item_1)!
		item_2 := iter.next() or { return invalid_length(2, &name, 3) }
		auto_resolution_ms := field_option_u64(item_2)!.value
		finish_sequence(from_text, actual, 3)!
		return RequestUserInputArgs{ questions: questions, is_blocking: is_blocking, auto_resolution_ms: auto_resolution_ms }
	}
	mut questions := []RequestUserInputQuestion{}
	mut questions_seen := false
	mut is_blocking := false
	mut is_blocking_seen := false
	mut auto_resolution_ms := ?u64(none)
	mut auto_resolution_ms_seen := false
	mut iter := std_iter.owned_array(input.fields).into_iter()
	for {
		entry := iter.next() or { break }
		match entry.name {
			'questions' {
				if questions_seen { return error('duplicate field `questions`') }
				questions = field_questions(entry.value)!
				questions_seen = true
			}
			'isBlocking' {
				if is_blocking_seen { return error('duplicate field `isBlocking`') }
				is_blocking = field_bool(entry.value)!
				is_blocking_seen = true
			}
			'autoResolutionMs' {
				if auto_resolution_ms_seen { return error('duplicate field `autoResolutionMs`') }
				auto_resolution_ms = field_option_u64(entry.value)!.value
				auto_resolution_ms_seen = true
			}
			else {}
		}
	}
	if !questions_seen { return error('missing field `questions`') }
	if !is_blocking_seen { return error('missing field `isBlocking`') }
	return RequestUserInputArgs{ questions: questions, is_blocking: is_blocking, auto_resolution_ms: auto_resolution_ms }
}

pub fn RequestUserInputAnswer.deserialize_json(text &string) !RequestUserInputAnswer {
	return deserialize_answer(raw_input(text)!)
}

pub fn RequestUserInputAnswer.deserialize_value(value serde_json.Value) !RequestUserInputAnswer {
	return deserialize_answer(FieldValue(value))
}

fn deserialize_answer(value FieldValue) !RequestUserInputAnswer {
	name := 'RequestUserInputAnswer'
	expected := 'struct RequestUserInputAnswer'
	input := struct_input(value, &expected)!
	if input.is_sequence {
		actual := input.sequence.len
		from_text := input.from_text
		mut iter := std_iter.owned_array(input.sequence).into_iter()
		item_0 := iter.next() or { return invalid_length(0, &name, 1) }
		answers := field_strings(item_0)!
		finish_sequence(from_text, actual, 1)!
		return RequestUserInputAnswer{ answers: answers }
	}
	mut answers := []string{}
	mut answers_seen := false
	mut iter := std_iter.owned_array(input.fields).into_iter()
	for {
		entry := iter.next() or { break }
		match entry.name {
			'answers' {
				if answers_seen { return error('duplicate field `answers`') }
				answers = field_strings(entry.value)!
				answers_seen = true
			}
			else {}
		}
	}
	if !answers_seen { return error('missing field `answers`') }
	return RequestUserInputAnswer{ answers: answers }
}

pub fn RequestUserInputResponse.deserialize_json(text &string) !RequestUserInputResponse {
	return deserialize_response(raw_input(text)!)
}

pub fn RequestUserInputResponse.deserialize_value(value serde_json.Value) !RequestUserInputResponse {
	return deserialize_response(FieldValue(value))
}

fn deserialize_response(value FieldValue) !RequestUserInputResponse {
	name := 'RequestUserInputResponse'
	expected := 'struct RequestUserInputResponse'
	input := struct_input(value, &expected)!
	if input.is_sequence {
		actual := input.sequence.len
		from_text := input.from_text
		mut iter := std_iter.owned_array(input.sequence).into_iter()
		item_0 := iter.next() or { return invalid_length(0, &name, 1) }
		answers := field_answers(item_0)!
		finish_sequence(from_text, actual, 1)!
		return RequestUserInputResponse{ answers: answers }
	}
	mut answers := map[string]RequestUserInputAnswer{}
	mut answers_seen := false
	mut iter := std_iter.owned_array(input.fields).into_iter()
	for {
		entry := iter.next() or { break }
		match entry.name {
			'answers' {
				if answers_seen { return error('duplicate field `answers`') }
				answers = field_answers(entry.value)!
				answers_seen = true
			}
			else {}
		}
	}
	if !answers_seen { return error('missing field `answers`') }
	return RequestUserInputResponse{ answers: answers }
}

fn deserialize_wire_event(value FieldValue) !WireRequestUserInputEvent {
	name := 'WireRequestUserInputEvent'
	expected := 'struct WireRequestUserInputEvent'
	input := struct_input(value, &expected)!
	if input.is_sequence {
		actual := input.sequence.len
		from_text := input.from_text
		mut iter := std_iter.owned_array(input.sequence).into_iter()
		item_0 := iter.next() or { return invalid_length(0, &name, 5) }
		call_id := field_string(item_0)!
		turn_id := if item := iter.next() { field_string(item)! } else { '' }
		item_2 := iter.next() or { return invalid_length(2, &name, 5) }
		questions := field_questions(item_2)!
		item_3 := iter.next() or { return invalid_length(3, &name, 5) }
		is_blocking := field_option_bool(item_3)!.value
		item_4 := iter.next() or { return invalid_length(4, &name, 5) }
		auto_resolution_ms := field_option_u64(item_4)!.value
		finish_sequence(from_text, actual, 5)!
		return WireRequestUserInputEvent{ call_id: call_id, turn_id: turn_id, questions: questions, is_blocking: is_blocking, auto_resolution_ms: auto_resolution_ms }
	}
	mut call_id := ''
	mut call_id_seen := false
	mut turn_id := ''
	mut turn_id_seen := false
	mut questions := []RequestUserInputQuestion{}
	mut questions_seen := false
	mut is_blocking := ?bool(none)
	mut is_blocking_seen := false
	mut auto_resolution_ms := ?u64(none)
	mut auto_resolution_ms_seen := false
	mut iter := std_iter.owned_array(input.fields).into_iter()
	for {
		entry := iter.next() or { break }
		match entry.name {
			'call_id' {
				if call_id_seen { return error('duplicate field `call_id`') }
				call_id = field_string(entry.value)!
				call_id_seen = true
			}
			'turn_id' {
				if turn_id_seen { return error('duplicate field `turn_id`') }
				turn_id = field_string(entry.value)!
				turn_id_seen = true
			}
			'questions' {
				if questions_seen { return error('duplicate field `questions`') }
				questions = field_questions(entry.value)!
				questions_seen = true
			}
			'isBlocking' {
				if is_blocking_seen { return error('duplicate field `isBlocking`') }
				is_blocking = field_option_bool(entry.value)!.value
				is_blocking_seen = true
			}
			'autoResolutionMs' {
				if auto_resolution_ms_seen { return error('duplicate field `autoResolutionMs`') }
				auto_resolution_ms = field_option_u64(entry.value)!.value
				auto_resolution_ms_seen = true
			}
			else {}
		}
	}
	if !call_id_seen { return error('missing field `call_id`') }
	if !questions_seen { return error('missing field `questions`') }
	return WireRequestUserInputEvent{ call_id: call_id, turn_id: turn_id, questions: questions, is_blocking: is_blocking, auto_resolution_ms: auto_resolution_ms }
}

// The source's handwritten Deserialize implementation consumes the private wire
// value and unwraps only is_blocking to true. No other default is introduced.
pub fn RequestUserInputEvent.deserialize_json(text &string) !RequestUserInputEvent {
	return deserialize_event(raw_input(text)!)
}

pub fn RequestUserInputEvent.deserialize_value(value serde_json.Value) !RequestUserInputEvent {
	return deserialize_event(FieldValue(value))
}

fn deserialize_event(value FieldValue) !RequestUserInputEvent {
	wire := deserialize_wire_event(value)!
	return RequestUserInputEvent{
		call_id:            wire.call_id
		turn_id:            wire.turn_id
		questions:          wire.questions
		is_blocking:        wire.is_blocking or { true }
		auto_resolution_ms: wire.auto_resolution_ms
	}
}

fn field_questions(value FieldValue) ![]RequestUserInputQuestion {
	mut questions := []RequestUserInputQuestion{}
	mut iter := std_iter.owned_array(field_sequence(value)!).into_iter()
	for {
		item := iter.next() or { break }
		questions << deserialize_question(item)!
	}
	return questions
}

fn field_options(value FieldValue) !OptionOptions {
	if field_is_null(&value) { return OptionOptions{} }
	mut options := []RequestUserInputQuestionOption{}
	mut iter := std_iter.owned_array(field_sequence(value)!).into_iter()
	for {
		item := iter.next() or { break }
		options << deserialize_question_option(item)!
	}
	return OptionOptions{ value: options }
}

fn field_strings(value FieldValue) ![]string {
	mut strings := []string{}
	mut iter := std_iter.owned_array(field_sequence(value)!).into_iter()
	for {
		item := iter.next() or { break }
		strings << field_string(item)!
	}
	return strings
}

fn field_answers(value FieldValue) !map[string]RequestUserInputAnswer {
	mut answers := map[string]RequestUserInputAnswer{}
	mut iter := std_iter.owned_array(field_map(value)!).into_iter()
	for {
		entry := iter.next() or { break }
		// Serde's HashMap visitor inserts every entry, replacing duplicate keys.
		answers[entry.name] = deserialize_answer(entry.value)!
	}
	return answers
}
