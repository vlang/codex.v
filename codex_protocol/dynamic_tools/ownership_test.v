module dynamic_tools

import serde_json

fn owned_text(text &string) string {
	$if ownership ? {
		return text.to_owned()
	}
	return text.clone()
}

fn test_borrowed_codecs_clone_and_comparison_preserve_heap_owners() ! {
	literal := '{"type":"namespace","name":"suite","description":"owned description","tools":[{"type":"function","name":"find","description":"owned function","inputSchema":{"nested":[1,"value",true]},"deferLoading":true}]}'
	text := owned_text(&literal)
	first := DynamicToolSpec.deserialize_json(&text)!
	second := DynamicToolSpec.deserialize_json(&text)!
	assert first == second
	assert text == literal
	first_clone := first.clone()
	second_clone := first.clone()
	assert first_clone == second_clone
	assert first.equals(&first_clone)
	assert first.serialize_json()! == literal
	assert first.serialize_json()! == literal
	assert first.namespace.tools[0].function.name == 'find'
	assert first.namespace.description == 'owned description'
	assert first_clone.namespace.tools[0].function.input_schema.to_string() == '{"nested":[1,"value",true]}'
}

fn test_consuming_value_path_preserves_explicit_clone_boundary() ! {
	literal := '{"type":"function","name":"find","description":"owned","inputSchema":{"type":"object","properties":{"q":{"type":"string"}}}}'
	text := owned_text(&literal)
	value := serde_json.from_str(&text)!
	first := DynamicToolSpec.from_value(value.clone())!
	second := DynamicToolSpec.from_value(value.clone())!
	assert first == second
	assert value.to_string() == literal
	assert text == literal
	assert first.function.name == 'find'
	assert first.function.description == 'owned'
	assert first.function.input_schema.to_string() == '{"type":"object","properties":{"q":{"type":"string"}}}'
}

fn test_legacy_grouping_moves_owned_names_and_schema() ! {
	literal := '[{"namespace":"suite","name":"first","description":"first description","inputSchema":{"nested":["one"]}},{"namespace":"suite","name":"second","description":"second description","inputSchema":{"nested":["two"]}},{"name":"standalone","description":"plain","inputSchema":{}}]'
	text := owned_text(&literal)
	first := deserialize_dynamic_tool_specs(&text)!
	second := deserialize_dynamic_tool_specs(&text)!
	assert first.tools == second.tools
	assert first.tools[0].namespace.name == 'suite'
	assert first.tools[0].namespace.tools[0].function.input_schema.to_string() == '{"nested":["one"]}'
	assert first.tools[0].namespace.tools[1].function.input_schema.to_string() == '{"nested":["two"]}'
	assert first.tools[1].function.name == 'standalone'
	assert text == literal
}

fn test_request_and_response_repeated_borrows_retain_owners() ! {
	literal := '{"callId":"call-owned","turnId":"turn-owned","startedAtMs":77,"namespace":"suite-owned","tool":"find-owned","arguments":{"q":"owned"}}'
	text := owned_text(&literal)
	request := DynamicToolCallRequest.deserialize_json(&text)!
	first := request.clone()
	second := request.clone()
	assert first == second
	assert request.equals(&first)
	assert request.serialize_json()! == literal
	assert request.serialize_json()! == literal
	assert request.namespace or { panic('missing namespace') } == 'suite-owned'
	assert text == literal
	response_literal := '{"contentItems":[{"type":"inputText","text":"owned text"},{"type":"inputImage","imageUrl":"owned image"},{"type":"inputAudio","audioUrl":"owned audio"}],"success":false}'
	response_text := owned_text(&response_literal)
	response := DynamicToolResponse.deserialize_json(&response_text)!
	response_first := response.clone()
	response_second := response.clone()
	assert response_first == response_second
	assert response.equals(&response_first)
	assert response.serialize_json()! == response_literal
	assert response.serialize_json()! == response_literal
	assert response.content_items[0].text == 'owned text'
	assert response.content_items[1].image_url == 'owned image'
	assert response.content_items[2].audio_url == 'owned audio'
	assert response_text == response_literal
}

struct DebugTrace {
mut:
	events []string
	fail   bool
}

struct StructTrace {
mut:
	trace &DebugTrace
}

struct TupleTrace {
mut:
	trace &DebugTrace
}

fn (mut trace DebugTrace) debug_struct(name &string) StructTrace {
	trace.events << name.clone()
	return StructTrace{ trace: &trace }
}

fn (mut trace DebugTrace) debug_tuple(name &string) TupleTrace {
	trace.events << name.clone()
	return TupleTrace{ trace: &trace }
}

fn (mut builder StructTrace) field[T](name &string, value &T) {
	builder.trace.events << name.clone()
	$if T is BorrowedCallNamespace {
		if namespace := value.owner.namespace { builder.trace.events << namespace.clone() }
	} $else $if T is string {
		builder.trace.events << value.clone()
	}
}

fn (mut builder TupleTrace) field[T](value &T) {
	$if T is DynamicToolFunctionSpec {
		builder.trace.events << value.name.clone()
	} $else $if T is DynamicToolNamespaceSpec {
		builder.trace.events << value.name.clone()
	}
}

fn (mut builder StructTrace) finish() ! {
	if builder.trace.fail { return error('caller formatter failure') }
	builder.trace.events << 'finish'
}

fn (mut builder TupleTrace) finish() ! {
	if builder.trace.fail { return error('caller formatter failure') }
	builder.trace.events << 'finish'
}

fn test_debug_delegates_variant_fields_and_errors_to_borrowed_formatter() ! {
	literal := '{"type":"function","name":"find","description":"desc","inputSchema":{}}'
	text := owned_text(&literal)
	tool := DynamicToolSpec.deserialize_json(&text)!
	mut variant_trace := DebugTrace{}
	tool.debug_fmt(mut variant_trace)!
	tool.debug_fmt(mut variant_trace)!
	assert variant_trace.events == ['Function', 'find', 'finish', 'Function', 'find', 'finish']
	mut function_trace := DebugTrace{}
	tool.function.debug_fmt(mut function_trace)!
	assert function_trace.events == ['DynamicToolFunctionSpec', 'name', 'find', 'description',
		'desc', 'input_schema', 'defer_loading', 'finish']
	request_literal := '{"callId":"c","turnId":"t","namespace":"ns","tool":"find","arguments":null}'
	request_text := owned_text(&request_literal)
	request := DynamicToolCallRequest.deserialize_json(&request_text)!
	mut request_trace := DebugTrace{}
	request.debug_fmt(mut request_trace)!
	assert request_trace.events == ['DynamicToolCallRequest', 'call_id', 'c', 'turn_id', 't',
		'started_at_ms', 'namespace', 'ns', 'tool', 'find', 'arguments', 'finish']
	mut failed_trace := DebugTrace{ fail: true }
	if _ := request.debug_fmt(mut failed_trace) {
		assert false
	} else {
		assert err.msg() == 'caller formatter failure'
	}
	assert request.namespace or { panic('missing namespace') } == 'ns'
	assert request_text == request_literal
	assert tool.function.name == 'find'
	assert text == literal
}

fn test_debug_namespace_and_response_variants_keep_payloads() ! {
	namespace_text := '{"type":"namespace","name":"suite","description":"namespace description","tools":[{"type":"function","name":"lookup","description":"","inputSchema":{}}]}'
	tool := DynamicToolSpec.deserialize_json(&namespace_text)!
	mut variant_trace := DebugTrace{}
	tool.debug_fmt(mut variant_trace)!
	assert variant_trace.events == ['Namespace', 'suite', 'finish']
	mut namespace_trace := DebugTrace{}
	tool.namespace.debug_fmt(mut namespace_trace)!
	assert namespace_trace.events == ['DynamicToolNamespaceSpec', 'name', 'suite', 'description',
		'namespace description', 'tools', 'finish']
	mut function_trace := DebugTrace{}
	tool.namespace.tools[0].debug_fmt(mut function_trace)!
	assert function_trace.events == ['Function', 'lookup', 'finish']
	response_text := '{"contentItems":[{"type":"inputText","text":"text"},{"type":"inputImage","imageUrl":"image"},{"type":"inputAudio","audioUrl":"audio"}],"success":true}'
	response := DynamicToolResponse.deserialize_json(&response_text)!
	mut response_trace := DebugTrace{}
	response.debug_fmt(mut response_trace)!
	assert response_trace.events == ['DynamicToolResponse', 'content_items', 'success', 'finish']
	mut items_trace := DebugTrace{}
	for index in 0 .. response.content_items.len {
		response.content_items[index].debug_fmt(mut items_trace)!
	}
	assert items_trace.events == ['InputText', 'text', 'text', 'finish', 'InputImage', 'image_url',
		'image', 'finish', 'InputAudio', 'audio_url', 'audio', 'finish']
	assert response.serialize_json()! == response_text
}
