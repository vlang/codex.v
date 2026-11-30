module dynamic_tools

import serde_json

// dynamic_tools.rs has no inline tests. These checks exercise its concrete V
// representation and serde expansion, including the legacy fixture used by
// protocol.rs::session_meta_normalizes_legacy_dynamic_tools.
fn test_legacy_session_fixture_retains_group_and_defer_precedence() ! {
	text := '[{"namespace":"legacy_app","name":"lookup_ticket","description":"Look up a ticket","inputSchema":{"type":"object","properties":{}},"exposeToContext":false},{"namespace":"legacy_app","name":"update_ticket","description":"Update a ticket","inputSchema":{"type":"object","properties":{}},"deferLoading":false,"exposeToContext":false}]'
	schema_text := '{"type":"object","properties":{}}'
	schema := serde_json.from_str(&schema_text)!
	result := deserialize_dynamic_tool_specs(&text)!
	expected := [DynamicToolSpec{
		kind:      .namespace
		namespace: DynamicToolNamespaceSpec{
			name:        'legacy_app'
			description: ''
			tools:       [
				DynamicToolNamespaceTool{
					function: DynamicToolFunctionSpec{
						name:          'lookup_ticket'
						description:   'Look up a ticket'
						input_schema:  schema.clone()
						defer_loading: true
					}
				},
				DynamicToolNamespaceTool{
					function: DynamicToolFunctionSpec{
						name:          'update_ticket'
						description:   'Update a ticket'
						input_schema:  schema.clone()
						defer_loading: false
					}
				},
			]
		}
	}]
	assert result.has_value
	assert result.tools == expected
	assert schema.to_string() == schema_text
}

fn test_legacy_default_and_explicit_defer_loading_branches() ! {
	text := '[{"name":"default","description":"","inputSchema":null},{"name":"visible","description":"","inputSchema":{},"exposeToContext":true},{"name":"hidden","description":"","inputSchema":{},"exposeToContext":false},{"name":"explicit","description":"","inputSchema":{},"deferLoading":true,"exposeToContext":true},{"name":"nulls","description":"","inputSchema":{},"deferLoading":null,"exposeToContext":null}]'
	result := deserialize_dynamic_tool_specs(&text)!
	assert result.tools.len == 5
	for index, expected in [false, false, true, true, false] {
		assert result.tools[index].kind == .function
		assert result.tools[index].function.defer_loading == expected
	}
	assert result.tools[0].function.input_schema.is_null()
}

fn test_namespace_grouping_retains_first_occurrence_and_function_order() ! {
	text := '[{"namespace":"b","name":"b1","description":"","inputSchema":{}},{"name":"plain1","description":"","inputSchema":{}},{"namespace":"a","name":"a1","description":"","inputSchema":{}},{"namespace":"b","name":"b2","description":"","inputSchema":{}},{"namespace":"","name":"empty","description":"","inputSchema":{}},{"name":"plain2","description":"","inputSchema":{}}]'
	result := deserialize_dynamic_tool_specs(&text)!
	assert result.tools.len == 5
	assert result.tools[0].namespace.name == 'b'
	assert result.tools[0].namespace.description == ''
	assert result.tools[0].namespace.tools.map(it.function.name) == ['b1', 'b2']
	assert result.tools[1].function.name == 'plain1'
	assert result.tools[2].namespace.name == 'a'
	assert result.tools[3].kind == .namespace
	assert result.tools[3].namespace.name == ''
	assert result.tools[4].function.name == 'plain2'
}

fn test_canonical_normalization_preserves_explicit_namespace_description() ! {
	text := '[{"type":"function","name":"plain","description":"p","inputSchema":null},{"type":"namespace","name":"suite","description":"Suite description","tools":[{"type":"function","name":"find","description":"f","inputSchema":{"n":18446744073709551616},"deferLoading":true}]}]'
	result := deserialize_dynamic_tool_specs(&text)!
	assert result.has_value
	assert result.tools.len == 2
	assert result.tools[1].namespace.description == 'Suite description'
	assert result.tools[1].namespace.tools[0].function.input_schema.to_string() == '{"n":18446744073709551616}'
	assert result.tools[1].namespace.tools[0].function.defer_loading
	encoded := result.tools[1].serialize_json()!
	decoded := DynamicToolSpec.deserialize_json(&encoded)!
	assert decoded == result.tools[1]
}

fn test_mixed_format_detection_includes_nested_namespace_tools() {
	inputs := [
		'[{"type":"function","name":"a","description":"","inputSchema":{}},{"name":"b","description":"","inputSchema":{}}]',
		'[{"type":"function","namespace":null,"name":"a","description":"","inputSchema":{}}]',
		'[{"type":"function","exposeToContext":null,"name":"a","description":"","inputSchema":{}}]',
		'[{"type":"namespace","name":"n","description":"","tools":[{"name":"b","description":"","inputSchema":{}}]}]',
		'[{"type":"namespace","name":"n","description":"","tools":[{"type":"function","namespace":"n","name":"b","description":"","inputSchema":{}}]}]',
		'[{"type":"function","name":"a","description":"","inputSchema":{}},null]',
	]
	for index in 0 .. inputs.len {
		if _ := deserialize_dynamic_tool_specs(&inputs[index]) {
			assert false, inputs[index]
		} else {
			assert err.msg() == 'dynamic tools must use either canonical or legacy format consistently'
		}
	}
}

fn test_optional_tools_distinguishes_null_empty_and_invalid() ! {
	null_text := 'null'
	empty_text := '[]'
	assert !deserialize_dynamic_tool_specs(&null_text)!.has_value
	empty := deserialize_dynamic_tool_specs(&empty_text)!
	assert empty.has_value
	assert empty.tools.len == 0
	invalid := '{}'
	if _ := deserialize_dynamic_tool_specs(&invalid) {
		assert false
	}
	invalid_entry := '[{"name":"n","inputSchema":{}}]'
	if _ := deserialize_dynamic_tool_specs(&invalid_entry) {
		assert false
	} else {
		assert err.msg() == 'missing field `description`'
	}
}

fn test_function_serde_field_rules_and_sequence_defaults() ! {
	text := '{"name":"na\\\"me","description":"λ","inputSchema":{"x":true},"ignored":{"nested":[1,2]}}'
	tool := DynamicToolFunctionSpec.deserialize_json(&text)!
	assert !tool.defer_loading
	assert tool.serialize_json()! == '{"name":"na\\\"me","description":"λ","inputSchema":{"x":true}}'
	sequence := '["na\\\"me","λ",{"x":true}]'
	assert DynamicToolFunctionSpec.deserialize_json(&sequence)! == tool
	true_sequence := '["na\\\"me","λ",{"x":true},true]'
	deferred := DynamicToolFunctionSpec.deserialize_json(&true_sequence)!
	assert deferred.serialize_json()!.ends_with(',"deferLoading":true}')
	duplicate := '{"name":"a","name":"b","description":"","inputSchema":{}}'
	if _ := DynamicToolFunctionSpec.deserialize_json(&duplicate) {
		assert false
	} else {
		assert err.msg() == 'duplicate field `name`'
	}
	null_bool := '{"name":"a","description":"","inputSchema":{},"deferLoading":null}'
	if _ := DynamicToolFunctionSpec.deserialize_json(&null_bool) {
		assert false
	}
	short := '["name"]'
	if _ := DynamicToolFunctionSpec.deserialize_json(&short) {
		assert false
	} else {
		assert err.msg() == 'invalid length 1, expected struct DynamicToolFunctionSpec with 4 elements'
	}
	trailing := '["n","d",{},false,0]'
	if _ := DynamicToolFunctionSpec.deserialize_json(&trailing) {
		assert false
	}
}

fn test_tagged_serde_preserves_nested_duplicates_and_case() ! {
	duplicate := '{"type":"namespace","name":"n","description":"d","tools":[{"type":"function","name":"first","name":"second","description":"","inputSchema":{}}]}'
	if _ := DynamicToolSpec.deserialize_json(&duplicate) {
		assert false
	} else {
		assert err.msg() == 'duplicate field `name`'
	}
	duplicate_tag := '{"type":"function","type":"function","name":"f","description":"","inputSchema":{}}'
	if _ := DynamicToolSpec.deserialize_json(&duplicate_tag) {
		assert false
	} else {
		assert err.msg() == 'duplicate field `type`'
	}
	wrong_case := '{"type":"Function","name":"f","description":"","inputSchema":{}}'
	if _ := DynamicToolSpec.deserialize_json(&wrong_case) {
		assert false
	}
	sequence := '["function","f","d",{}]'
	tool := DynamicToolSpec.deserialize_json(&sequence)!
	assert tool.kind == .function
	assert tool.function.name == 'f'
	bad_namespace := '{"type":"namespace","name":"n","description":"d","tools":[{"type":"namespace","name":"x","description":"","tools":[]}]}'
	if _ := DynamicToolSpec.deserialize_json(&bad_namespace) {
		assert false
	} else {
		assert err.msg() == 'unknown variant `namespace`, expected `function`'
	}
}

fn test_call_request_defaults_required_fields_and_integer_range() ! {
	text := '{"callId":"c","turnId":"t","tool":"run","arguments":{"x":1}}'
	request := DynamicToolCallRequest.deserialize_json(&text)!
	assert request.started_at_ms == 0
	assert request.namespace == none
	assert request.serialize_json()! == '{"callId":"c","turnId":"t","startedAtMs":0,"namespace":null,"tool":"run","arguments":{"x":1}}'
	sequence := '["c","t",0,null,"run",{"x":1}]'
	assert DynamicToolCallRequest.deserialize_json(&sequence)! == request
	minimum := '{"callId":"c","turnId":"t","startedAtMs":-9223372036854775808,"namespace":"suite","tool":"run","arguments":null}'
	assert DynamicToolCallRequest.deserialize_json(&minimum)!.started_at_ms == i64(-9223372036854775807) - 1
	for scalar in ['null', '1.0', '9223372036854775808', '-9223372036854775809', '"1"'] {
		invalid := '{"callId":"c","turnId":"t","startedAtMs":${scalar},"tool":"run","arguments":null}'
		if _ := DynamicToolCallRequest.deserialize_json(&invalid) {
			assert false, scalar
		}
	}
	missing := '{"callId":"c","turnId":"t","tool":"run"}'
	if _ := DynamicToolCallRequest.deserialize_json(&missing) {
		assert false
	} else {
		assert err.msg() == 'missing field `arguments`'
	}
}

fn test_response_preserves_all_output_variants_and_duplicate_rules() ! {
	text := '{"contentItems":[{"type":"inputText","text":"ok"},{"type":"inputImage","imageUrl":"data:image/png;base64,AA"},{"type":"inputAudio","audioUrl":"data:audio/wav;base64,BB"}],"success":true}'
	response := DynamicToolResponse.deserialize_json(&text)!
	assert response.success
	assert response.content_items.len == 3
	assert response.serialize_json()! == text
	assert response == response.clone()
	sequence := '[[{"type":"inputText","text":"ok"}],false]'
	assert !DynamicToolResponse.deserialize_json(&sequence)!.success
	duplicate := '{"contentItems":[{"type":"inputText","text":"one","text":"two"}],"success":false}'
	if _ := DynamicToolResponse.deserialize_json(&duplicate) {
		assert false
	} else {
		assert err.msg() == 'duplicate field `text`'
	}
	missing := '{"contentItems":[]}'
	if _ := DynamicToolResponse.deserialize_json(&missing) {
		assert false
	} else {
		assert err.msg() == 'missing field `success`'
	}
}

fn test_owned_value_deserialization_and_text_visitors_agree() ! {
	texts := [
		'{"type":"function","name":"find","description":"d","inputSchema":{"type":"object"},"deferLoading":true}',
		'{"type":"namespace","name":"n","description":"d","tools":[{"type":"function","name":"find","description":"","inputSchema":null}]}',
	]
	for index in 0 .. texts.len {
		value := serde_json.from_str(&texts[index])!
		owned := DynamicToolSpec.from_value(value)!
		borrowed_text := DynamicToolSpec.deserialize_json(&texts[index])!
		assert owned == borrowed_text
		assert owned == owned.clone()
	}
}

fn test_dynamic_serde_rejects_invalid_utf8_at_string_boundary() {
	prefix := '{"name":"'
	suffix := '","description":"","inputSchema":{}}'
	mut bytes := prefix.bytes()
	bytes << u8(0xff)
	bytes << suffix.bytes()
	invalid := bytes.bytestr()
	if _ := DynamicToolFunctionSpec.deserialize_json(&invalid) {
		assert false
	}
}

fn test_known_nested_fields_retain_source_recursion_budget() ! {
	accepted_schema := '['.repeat(126) + 'null' + ']'.repeat(126)
	accepted := '{"name":"f","description":"","inputSchema":${accepted_schema}}'
	_ := DynamicToolFunctionSpec.deserialize_json(&accepted)!
	rejected_schema := '['.repeat(127) + 'null' + ']'.repeat(127)
	rejected := '{"name":"f","description":"","inputSchema":${rejected_schema}}'
	if _ := DynamicToolFunctionSpec.deserialize_json(&rejected) {
		assert false
	} else {
		assert err.msg().contains('recursion limit exceeded')
	}
	// Unknown fields use IgnoredAny, whose iterative parser has no container
	// recursion limit. Known schema fields use the concrete Value visitor.
	ignored := '{"name":"f","description":"","inputSchema":null,"ignored":${rejected_schema}}'
	_ := DynamicToolFunctionSpec.deserialize_json(&ignored)!
	nested_accepted_schema := '['.repeat(124) + 'null' + ']'.repeat(124)
	nested_accepted := '{"name":"n","description":"","tools":[{"type":"function","name":"f","description":"","inputSchema":${nested_accepted_schema}}]}'
	_ := DynamicToolNamespaceSpec.deserialize_json(&nested_accepted)!
	nested_rejected_schema := '['.repeat(125) + 'null' + ']'.repeat(125)
	nested_rejected := '{"name":"n","description":"","tools":[{"type":"function","name":"f","description":"","inputSchema":${nested_rejected_schema}}]}'
	if _ := DynamicToolNamespaceSpec.deserialize_json(&nested_rejected) {
		assert false
	} else {
		assert err.msg().contains('recursion limit exceeded')
	}
}
