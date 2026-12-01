module request_user_input

import serde_json

fn heap_text(value string) string {
	$if ownership ? {
		return value.to_owned()
	}
	return value.clone()
}

struct RequestDebug {
mut:
	events []string
	fail   bool
}

struct RequestDebugStruct {
mut:
	trace &RequestDebug
}

fn (mut formatter RequestDebug) debug_struct(name &string) RequestDebugStruct {
	formatter.events << name.clone()
	return RequestDebugStruct{ trace: &formatter }
}

fn (mut builder RequestDebugStruct) field[T](name &string, value &T) {
	builder.trace.events << name.clone()
	$if T is string {
		builder.trace.events << value.clone()
	} $else $if T is BorrowedQuestionOptions {
		if options := value.owner.options {
			for index in 0 .. options.len { builder.trace.events << options[index].label.clone() }
		}
	} $else $if T is DebugAutoResolutionMs {
		if milliseconds := value.value { builder.trace.events << milliseconds.str() }
	}
}

fn (mut builder RequestDebugStruct) finish() ! {
	if builder.trace.fail { return error('caller formatter failure') }
	builder.trace.events << 'finish'
}

fn owned_question() RequestUserInputQuestion {
	return RequestUserInputQuestion{
		id:        heap_text('question')
		header:    heap_text('Choice')
		question:  heap_text('Continue?')
		is_other:  true
		is_secret: true
		options:   [RequestUserInputQuestionOption{ label: heap_text('Yes'), description: heap_text('Continue.') }]
	}
}

fn test_nested_question_options_clone_and_codecs_preserve_heap_owners() ! {
	question := owned_question()
	args := RequestUserInputArgs{ questions: [question.clone()], is_blocking: true, auto_resolution_ms: u64(99) }
	event := RequestUserInputEvent{ call_id: heap_text('call'), turn_id: heap_text('turn'), questions: [question.clone()], is_blocking: false, auto_resolution_ms: u64(99) }
	for _ in 0 .. 2 {
		assert question.clone() == question
		assert args.clone() == args
		assert event.clone() == event
		question_json := question.serialize_json()!
		args_json := args.serialize_json()!
		event_json := event.serialize_json()!
		for _ in 0 .. 2 {
			assert RequestUserInputQuestion.deserialize_json(&question_json)! == question
			assert RequestUserInputArgs.deserialize_json(&args_json)! == args
			assert RequestUserInputEvent.deserialize_json(&event_json)! == event
		}
		assert RequestUserInputQuestion.deserialize_value(serde_json.from_str(&question_json)!)! == question
		assert RequestUserInputArgs.deserialize_value(serde_json.from_str(&args_json)!)! == args
		assert RequestUserInputEvent.deserialize_value(serde_json.from_str(&event_json)!)! == event
		assert question_json.contains('Continue?')
		assert args_json.contains('99')
		assert event_json.contains('turn')
	}
	mut changed := event.clone()
	changed.call_id = heap_text('changed')
	changed.questions[0].id = heap_text('changed question')
	if mut options := changed.questions[0].options {
		options[0].label = heap_text('No')
	}
	assert changed != event
	assert event.call_id == 'call'
	assert event.turn_id == 'turn'
	assert event.questions[0] == question
	if options := question.options {
		assert options == [RequestUserInputQuestionOption{ label: 'Yes', description: 'Continue.' }]
	} else {
		assert false
	}
}

fn test_answer_map_clone_is_deep_and_equality_observes_keys_and_answer_order() ! {
	response := RequestUserInputResponse{
		answers: {
			heap_text('q'): RequestUserInputAnswer{ answers: [heap_text('first'), heap_text('second')] }
		}
	}
	for _ in 0 .. 2 {
		cloned := response.clone()
		assert cloned == response
		wire := response.serialize_json()!
		assert RequestUserInputResponse.deserialize_json(&wire)! == response
		assert RequestUserInputResponse.deserialize_value(serde_json.from_str(&wire)!)! == response
		assert response.answers['q'].clone() == RequestUserInputAnswer{
			answers: [
				'first',
				'second',
			]
		}
		assert wire.contains('second')
	}
	mut changed := response.clone()
	changed.answers['q'] = RequestUserInputAnswer{ answers: [heap_text('second'), heap_text('first')] }
	assert changed != response
	assert response.answers['q'].answers == ['first', 'second']
	wrong_key := RequestUserInputResponse{
		answers: {
			'r': RequestUserInputAnswer{ answers: ['first', 'second'] }
		}
	}
	assert wrong_key != response
}

fn test_debug_retains_source_names_option_owners_and_formatter_errors() ! {
	question := owned_question()
	args := RequestUserInputArgs{ questions: [question.clone()], is_blocking: true, auto_resolution_ms: u64(42) }
	event := RequestUserInputEvent{ call_id: heap_text('c'), turn_id: heap_text('t'), questions: [question.clone()], auto_resolution_ms: u64(42) }
	option := RequestUserInputQuestionOption{ label: heap_text('Yes'), description: heap_text('Continue.') }
	answer := RequestUserInputAnswer{ answers: [heap_text('Yes')] }
	response := RequestUserInputResponse{
		answers: {
			heap_text('q'): answer.clone()
		}
	}
	for _ in 0 .. 2 {
		mut trace := RequestDebug{}
		option.debug_fmt(mut trace)!
		question.debug_fmt(mut trace)!
		args.debug_fmt(mut trace)!
		answer.debug_fmt(mut trace)!
		response.debug_fmt(mut trace)!
		event.debug_fmt(mut trace)!
		assert trace.events == [
			'RequestUserInputQuestionOption',
			'label',
			'Yes',
			'description',
			'Continue.',
			'finish',
			'RequestUserInputQuestion',
			'id',
			'question',
			'header',
			'Choice',
			'question',
			'Continue?',
			'is_other',
			'is_secret',
			'options',
			'Yes',
			'finish',
			'RequestUserInputArgs',
			'questions',
			'is_blocking',
			'auto_resolution_ms',
			'42',
			'finish',
			'RequestUserInputAnswer',
			'answers',
			'finish',
			'RequestUserInputResponse',
			'answers',
			'finish',
			'RequestUserInputEvent',
			'call_id',
			'c',
			'turn_id',
			't',
			'questions',
			'is_blocking',
			'auto_resolution_ms',
			'42',
			'finish',
		]
	}
	mut failing := RequestDebug{ fail: true }
	if _ := question.debug_fmt(mut failing) {
		assert false
	} else {
		assert err.msg() == 'caller formatter failure'
	}
	if _ := args.debug_fmt(mut failing) {
		assert false
	} else {
		assert err.msg() == 'caller formatter failure'
	}
	if _ := event.debug_fmt(mut failing) {
		assert false
	} else {
		assert err.msg() == 'caller formatter failure'
	}
	assert question.id == 'question'
	assert question.header == 'Choice'
	assert args.questions == [question.clone()]
	assert event.questions == [question.clone()]
}

fn test_consuming_value_moves_out_strings_and_keeps_independent_source_clone() ! {
	text := heap_text('{"call_id":"heap-call","questions":[{"id":"q","header":"h","question":"?","options":[{"label":"yes","description":"d"}]}]}')
	source := serde_json.from_str(&text)!
	for _ in 0 .. 2 {
		event := RequestUserInputEvent.deserialize_value(source.clone())!
		assert event.call_id == 'heap-call'
		assert event.questions[0].id == 'q'
		assert event.questions[0].options != none
	}
	assert source.to_string() == text
	assert text.contains('heap-call')
}
