module request_user_input

import serde_json

// protocol/src/request_user_input_tests.rs, unchanged setup and full-object
// assertion. The exact literal constructs the source json! Value; the consuming
// adapter exercises from_value without serializing that Value back to text.
fn test_request_user_input_event_defaults_legacy_missing_is_blocking_to_true() ! {
	text := '{"call_id":"call-1","turn_id":"turn-1","questions":[{"id":"q1","header":"Confirm","question":"Continue?","options":[{"label":"Yes","description":"Continue."}]}],"autoResolutionMs":60000}'
	event := serde_json.from_value_owned(serde_json.from_str(&text)!, RequestUserInputEvent.deserialize_value)!
	assert event == RequestUserInputEvent{
		call_id:            'call-1'
		turn_id:            'turn-1'
		questions:          [RequestUserInputQuestion{
			id:        'q1'
			header:    'Confirm'
			question:  'Continue?'
			is_other:  false
			is_secret: false
			options:   [RequestUserInputQuestionOption{ label: 'Yes', description: 'Continue.' }]
		}]
		is_blocking:        true
		auto_resolution_ms: u64(60000)
	}
}

fn assert_json_error[T](text &string, expected &string, deserialize fn (&string) !T) {
	if _ := deserialize(text) {
		assert false, *text
	} else {
		assert err.msg() == *expected, err.msg()
	}
}

fn test_question_field_defaults_and_optional_options_preserve_wire_shape() ! {
	text := '{"id":"q","header":"h","question":"?"}'
	question := RequestUserInputQuestion.deserialize_json(&text)!
	expected := RequestUserInputQuestion{ id: 'q', header: 'h', question: '?' }
	assert question == expected
	assert question.serialize_json()! == '{"id":"q","header":"h","question":"?","isOther":false,"isSecret":false}'
	with_null := '{"id":"q","header":"h","question":"?","options":null}'
	assert RequestUserInputQuestion.deserialize_json(&with_null)! == expected
	with_empty := '{"id":"q","header":"h","question":"?","isOther":true,"isSecret":true,"options":[]}'
	empty := RequestUserInputQuestion.deserialize_json(&with_empty)!
	assert empty.options != none
	assert empty.is_other && empty.is_secret
	assert empty.serialize_json()! == with_empty
	assert empty != expected
	with_snake_case := '{"id":"q","header":"h","question":"?","is_other":true,"is_secret":true}'
	assert RequestUserInputQuestion.deserialize_json(&with_snake_case)! == expected
	for field in ['isOther', 'isSecret'] {
		invalid := '{"id":"q","header":"h","question":"?","${field}":null}'
		message := 'invalid type: null, expected a boolean'
		assert_json_error(&invalid, &message, RequestUserInputQuestion.deserialize_json)
	}
}

fn test_args_require_blocking_while_event_missing_or_null_defaults_true() ! {
	for suffix in ['', ',"isBlocking":null'] {
		text := '{"call_id":"c","questions":[]${suffix}}'
		assert RequestUserInputEvent.deserialize_json(&text)! == RequestUserInputEvent{ call_id: 'c', is_blocking: true }
		assert RequestUserInputEvent.deserialize_value(serde_json.from_str(&text)!)! == RequestUserInputEvent{ call_id: 'c', is_blocking: true }
	}
	explicit_false := '{"call_id":"c","questions":[],"isBlocking":false,"autoResolutionMs":0}'
	event := RequestUserInputEvent.deserialize_json(&explicit_false)!
	assert event == RequestUserInputEvent{ call_id: 'c', is_blocking: false, auto_resolution_ms: u64(0) }
	assert event.serialize_json()! == '{"call_id":"c","turn_id":"","questions":[],"isBlocking":false,"autoResolutionMs":0}'
	args_text := '{"questions":[],"isBlocking":false,"autoResolutionMs":null}'
	args := RequestUserInputArgs.deserialize_json(&args_text)!
	assert args == RequestUserInputArgs{ is_blocking: false }
	assert args.serialize_json()! == '{"questions":[],"isBlocking":false}'
	missing := '{"questions":[]}'
	missing_error := 'missing field `isBlocking`'
	assert_json_error(&missing, &missing_error, RequestUserInputArgs.deserialize_json)
	null_bool := '{"questions":[],"isBlocking":null}'
	null_error := 'invalid type: null, expected a boolean'
	assert_json_error(&null_bool, &null_error, RequestUserInputArgs.deserialize_json)
}

fn test_all_request_structs_support_source_sequences_and_typed_values() ! {
	option_text := '["yes","continue"]'
	assert RequestUserInputQuestionOption.deserialize_json(&option_text)! == RequestUserInputQuestionOption{ label: 'yes', description: 'continue' }
	question_text := '["q","h","?",false,true,[["yes","continue"]]]'
	question := RequestUserInputQuestion.deserialize_json(&question_text)!
	assert question == RequestUserInputQuestion.deserialize_value(serde_json.from_str(&question_text)!)!
	args_text := '[[' + question_text + '],false,17]'
	args := RequestUserInputArgs.deserialize_json(&args_text)!
	assert args == RequestUserInputArgs.deserialize_value(serde_json.from_str(&args_text)!)!
	assert args.questions == [question.clone()]
	assert args.auto_resolution_ms == ?u64(17)
	answer_text := '[["yes","other"]]'
	answer := RequestUserInputAnswer.deserialize_json(&answer_text)!
	assert answer == RequestUserInputAnswer{ answers: ['yes', 'other'] }
	assert answer == RequestUserInputAnswer.deserialize_value(serde_json.from_str(&answer_text)!)!
	response_text := '[{"q":' + answer_text + '}]'
	response := RequestUserInputResponse.deserialize_json(&response_text)!
	assert response == RequestUserInputResponse{
		answers: {
			'q': answer.clone()
		}
	}
	assert response == RequestUserInputResponse.deserialize_value(serde_json.from_str(&response_text)!)!
	event_text := '["c","t",[' + question_text + '],null,null]'
	event := RequestUserInputEvent.deserialize_json(&event_text)!
	assert event == RequestUserInputEvent{ call_id: 'c', turn_id: 't', questions: [question.clone()], is_blocking: true }
	assert event == RequestUserInputEvent.deserialize_value(serde_json.from_str(&event_text)!)!
}

fn test_sequence_missing_optional_fields_still_require_elements() {
	args_text := '[[],true]'
	args_error := 'invalid length 2, expected struct RequestUserInputArgs with 3 elements'
	assert_json_error(&args_text, &args_error, RequestUserInputArgs.deserialize_json)
	question_text := '["q","h","?"]'
	// The two bools have serde(default); the trailing Option does not.
	question_error := 'invalid length 5, expected struct RequestUserInputQuestion with 6 elements'
	assert_json_error(&question_text, &question_error, RequestUserInputQuestion.deserialize_json)
	event_text := '["c"]'
	event_error := 'invalid length 2, expected struct WireRequestUserInputEvent with 5 elements'
	assert_json_error(&event_text, &event_error, RequestUserInputEvent.deserialize_json)
	answer_text := '[]'
	answer_error := 'invalid length 0, expected struct RequestUserInputAnswer with 1 element'
	assert_json_error(&answer_text, &answer_error, RequestUserInputAnswer.deserialize_json)
}

fn test_sequence_extra_values_use_source_deserializer_specific_errors() ! {
	text := '["yes","continue",true]'
	message := 'trailing characters'
	assert_json_error(&text, &message, RequestUserInputQuestionOption.deserialize_json)
	if _ := RequestUserInputQuestionOption.deserialize_value(serde_json.from_str(&text)!) {
		assert false
	} else {
		assert err.msg() == 'invalid length 3, expected fewer elements in array'
	}
}

fn test_missing_fields_and_duplicates_follow_declaration_order() {
	empty := '{}'
	for pair in [
		['label', 'RequestUserInputQuestionOption'],
		['id', 'RequestUserInputQuestion'],
		['questions', 'RequestUserInputArgs'],
		['answers', 'RequestUserInputAnswer'],
		['answers', 'RequestUserInputResponse'],
		['call_id', 'RequestUserInputEvent'],
	] {
		message := 'missing field `${pair[0]}`'
		match pair[1] {
			'RequestUserInputQuestionOption' {
				assert_json_error(&empty, &message, RequestUserInputQuestionOption.deserialize_json)
			}
			'RequestUserInputQuestion' {
				assert_json_error(&empty, &message, RequestUserInputQuestion.deserialize_json)
			}
			'RequestUserInputArgs' {
				assert_json_error(&empty, &message, RequestUserInputArgs.deserialize_json)
			}
			'RequestUserInputAnswer' {
				assert_json_error(&empty, &message, RequestUserInputAnswer.deserialize_json)
			}
			'RequestUserInputResponse' {
				assert_json_error(&empty, &message, RequestUserInputResponse.deserialize_json)
			}
			else { assert_json_error(&empty, &message, RequestUserInputEvent.deserialize_json) }
		}
	}
	duplicate := '{"call_id":"c","questions":[],"isBlocking":null,"isBlocking":false}'
	duplicate_error := 'duplicate field `isBlocking`'
	assert_json_error(&duplicate, &duplicate_error, RequestUserInputEvent.deserialize_json)
	duplicate_options := '{"id":"q","header":"h","question":"?","options":null,"options":[]}'
	options_error := 'duplicate field `options`'
	assert_json_error(&duplicate_options, &options_error, RequestUserInputQuestion.deserialize_json)
	duplicate_delay := '{"questions":[],"isBlocking":true,"autoResolutionMs":null,"autoResolutionMs":1}'
	delay_error := 'duplicate field `autoResolutionMs`'
	assert_json_error(&duplicate_delay, &delay_error, RequestUserInputArgs.deserialize_json)
}

fn test_response_hash_map_replaces_duplicate_keys_after_visiting_each_value() ! {
	duplicate := '{"answers":{"q":{"answers":["first"]},"q":{"answers":["last"]}}}'
	response := RequestUserInputResponse.deserialize_json(&duplicate)!
	assert response == RequestUserInputResponse{
		answers: {
			'q': RequestUserInputAnswer{ answers: ['last'] }
		}
	}
	assert response == RequestUserInputResponse.deserialize_value(serde_json.from_str(&duplicate)!)!
	invalid_first := '{"answers":{"q":{},"q":{"answers":["last"]}}}'
	message := 'missing field `answers`'
	assert_json_error(&invalid_first, &message, RequestUserInputResponse.deserialize_json)
	assert response == RequestUserInputResponse.deserialize_value(serde_json.from_str(&invalid_first)!)!
	a_text := '{"answers":{"a":{"answers":["1"]},"b":{"answers":["2"]}}}'
	b_text := '{"answers":{"b":{"answers":["2"]},"a":{"answers":["1"]}}}'
	assert RequestUserInputResponse.deserialize_json(&a_text)! == RequestUserInputResponse.deserialize_json(&b_text)!
}

fn test_auto_resolution_uses_direct_u64_and_owned_number_deserializers() ! {
	maximum := '{"questions":[],"isBlocking":true,"autoResolutionMs":18446744073709551615}'
	args := RequestUserInputArgs.deserialize_json(&maximum)!
	assert args.auto_resolution_ms == ?u64(~u64(0))
	assert args == RequestUserInputArgs.deserialize_value(serde_json.from_str(&maximum)!)!
	assert args.serialize_json()! == maximum
	negative_zero := '{"questions":[],"isBlocking":true,"autoResolutionMs":-0}'
	message := 'invalid type: floating point `-0.0`, expected u64 at line 1 column 2'
	assert_json_error(&negative_zero, &message, RequestUserInputArgs.deserialize_json)
	assert RequestUserInputArgs.deserialize_value(serde_json.from_str(&negative_zero)!)!.auto_resolution_ms == ?u64(0)
	for number in ['-1', '1.0', '1e0', '18446744073709551616'] {
		text := '{"questions":[],"isBlocking":true,"autoResolutionMs":${number}}'
		if _ := RequestUserInputArgs.deserialize_value(serde_json.from_str(&text)!) {
			assert false
		} else {
			assert err.msg() == 'invalid number'
		}
	}
}

fn test_unknown_values_are_ignored_but_known_strings_validate_unicode() ! {
	unknown := '{"call_id":"c","questions":[],"extra":"\\uD800","extra":1e9999}'
	assert RequestUserInputEvent.deserialize_json(&unknown)! == RequestUserInputEvent{ call_id: 'c', is_blocking: true }
	invalid_byte := [u8(255)].bytestr()
	unknown_bytes := '{"call_id":"c","questions":[],"extra":"' + invalid_byte + '"}'
	assert RequestUserInputEvent.deserialize_json(&unknown_bytes)! == RequestUserInputEvent{ call_id: 'c', is_blocking: true }
	known_bytes := '{"call_id":"' + invalid_byte + '","questions":[]}'
	message := 'invalid unicode code point at line 1 column 3'
	assert_json_error(&known_bytes, &message, RequestUserInputEvent.deserialize_json)
	known_surrogate := '{"call_id":"\\uD800","questions":[]}'
	surrogate_error := 'unexpected end of hex escape at line 1 column 8'
	assert_json_error(&known_surrogate, &surrogate_error, RequestUserInputEvent.deserialize_json)
}
