module dynamic_tools

import serde_json
import std_iter

// Concrete expansions of serde_derive 1.0.228 struct visitors. The map
// visitor rejects repeated known fields, ignores unknown fields, and checks
// required fields in declaration order. The sequence visitor preserves each
// source field position, including its explicit default attribute.

pub fn DynamicToolFunctionSpec.deserialize_json(text &string) !DynamicToolFunctionSpec {
	return dynamic_tool_function_from_field(raw_input(text)!)
}

pub fn DynamicToolFunctionSpec.from_value(value serde_json.Value) !DynamicToolFunctionSpec {
	return dynamic_tool_function_from_field(FieldValue(value))
}

fn dynamic_tool_function_from_field(value FieldValue) !DynamicToolFunctionSpec {
	name := 'struct DynamicToolFunctionSpec'
	return dynamic_tool_function_from_input(struct_input(value, &name)!)
}

fn dynamic_tool_function_from_input(input StructInput) !DynamicToolFunctionSpec {
	if input.is_sequence {
		mut iter := std_iter.owned_array(input.sequence).into_iter()
		type_name := 'DynamicToolFunctionSpec'
		name_value := iter.next() or { return invalid_length(0, &type_name, 4) }
		name := field_string(name_value)!
		description_value := iter.next() or { return invalid_length(1, &type_name, 4) }
		description := field_string(description_value)!
		input_schema_value := iter.next() or { return invalid_length(2, &type_name, 4) }
		input_schema := field_json(input_schema_value)!
		mut defer_loading := false
		if item := iter.next() {
			defer_loading = field_bool(item)!
		}
		if _ := iter.next() { return error('trailing characters') }
		return DynamicToolFunctionSpec{ name: name, description: description, input_schema: input_schema, defer_loading: defer_loading }
	}
	mut name := ''
	mut name_seen := false
	mut description := ''
	mut description_seen := false
	mut input_schema := serde_json.Value{}
	mut input_schema_seen := false
	mut defer_loading := false
	mut defer_loading_seen := false
	mut iter := std_iter.owned_array(input.fields).into_iter()
	for {
		field := iter.next() or { break }
		match field.name {
			'name' {
				if name_seen { return error('duplicate field `name`') }
				name = field_string(field.value)!
				name_seen = true
			}
			'description' {
				if description_seen { return error('duplicate field `description`') }
				description = field_string(field.value)!
				description_seen = true
			}
			'inputSchema' {
				if input_schema_seen { return error('duplicate field `inputSchema`') }
				input_schema = field_json(field.value)!
				input_schema_seen = true
			}
			'deferLoading' {
				if defer_loading_seen { return error('duplicate field `deferLoading`') }
				defer_loading = field_bool(field.value)!
				defer_loading_seen = true
			}
			else {}
		}
	}
	if !name_seen { return error('missing field `name`') }
	if !description_seen { return error('missing field `description`') }
	if !input_schema_seen { return error('missing field `inputSchema`') }
	return DynamicToolFunctionSpec{ name: name, description: description, input_schema: input_schema, defer_loading: defer_loading }
}

pub fn DynamicToolNamespaceSpec.deserialize_json(text &string) !DynamicToolNamespaceSpec {
	return dynamic_tool_namespace_from_field(raw_input(text)!)
}

pub fn DynamicToolNamespaceSpec.from_value(value serde_json.Value) !DynamicToolNamespaceSpec {
	return dynamic_tool_namespace_from_field(FieldValue(value))
}

fn dynamic_tool_namespace_from_field(value FieldValue) !DynamicToolNamespaceSpec {
	name := 'struct DynamicToolNamespaceSpec'
	return dynamic_tool_namespace_from_input(struct_input(value, &name)!)
}

fn dynamic_tool_namespace_from_input(input StructInput) !DynamicToolNamespaceSpec {
	if input.is_sequence {
		mut iter := std_iter.owned_array(input.sequence).into_iter()
		type_name := 'DynamicToolNamespaceSpec'
		name_value := iter.next() or { return invalid_length(0, &type_name, 3) }
		name := field_string(name_value)!
		description_value := iter.next() or { return invalid_length(1, &type_name, 3) }
		description := field_string(description_value)!
		tools_value := iter.next() or { return invalid_length(2, &type_name, 3) }
		tools := field_namespace_tools(tools_value)!
		if _ := iter.next() { return error('trailing characters') }
		return DynamicToolNamespaceSpec{ name: name, description: description, tools: tools }
	}
	mut name := ''
	mut name_seen := false
	mut description := ''
	mut description_seen := false
	mut tools := []DynamicToolNamespaceTool{}
	mut tools_seen := false
	mut iter := std_iter.owned_array(input.fields).into_iter()
	for {
		field := iter.next() or { break }
		match field.name {
			'name' {
				if name_seen { return error('duplicate field `name`') }
				name = field_string(field.value)!
				name_seen = true
			}
			'description' {
				if description_seen { return error('duplicate field `description`') }
				description = field_string(field.value)!
				description_seen = true
			}
			'tools' {
				if tools_seen { return error('duplicate field `tools`') }
				tools = field_namespace_tools(field.value)!
				tools_seen = true
			}
			else {}
		}
	}
	if !name_seen { return error('missing field `name`') }
	if !description_seen { return error('missing field `description`') }
	if !tools_seen { return error('missing field `tools`') }
	return DynamicToolNamespaceSpec{ name: name, description: description, tools: tools }
}

pub fn DynamicToolCallRequest.deserialize_json(text &string) !DynamicToolCallRequest {
	return dynamic_tool_call_request_from_field(raw_input(text)!)
}

pub fn DynamicToolCallRequest.from_value(value serde_json.Value) !DynamicToolCallRequest {
	return dynamic_tool_call_request_from_field(FieldValue(value))
}

fn dynamic_tool_call_request_from_field(value FieldValue) !DynamicToolCallRequest {
	name := 'struct DynamicToolCallRequest'
	return dynamic_tool_call_request_from_input(struct_input(value, &name)!)
}

fn dynamic_tool_call_request_from_input(input StructInput) !DynamicToolCallRequest {
	if input.is_sequence {
		mut iter := std_iter.owned_array(input.sequence).into_iter()
		type_name := 'DynamicToolCallRequest'
		call_id_value := iter.next() or { return invalid_length(0, &type_name, 6) }
		call_id := field_string(call_id_value)!
		turn_id_value := iter.next() or { return invalid_length(1, &type_name, 6) }
		turn_id := field_string(turn_id_value)!
		mut started_at_ms := i64(0)
		if item := iter.next() {
			started_at_ms = field_i64(item)!
		}
		mut namespace := ?string(none)
		if item := iter.next() {
			optional := field_option_string(item)!
			namespace = optional.value
		}
		tool_value := iter.next() or { return invalid_length(4, &type_name, 6) }
		tool := field_string(tool_value)!
		arguments_value := iter.next() or { return invalid_length(5, &type_name, 6) }
		arguments_json := field_json(arguments_value)!
		if _ := iter.next() { return error('trailing characters') }
		return DynamicToolCallRequest{ call_id: call_id, turn_id: turn_id, started_at_ms: started_at_ms, namespace: namespace, tool: tool, arguments: arguments_json }
	}
	mut call_id := ''
	mut call_id_seen := false
	mut turn_id := ''
	mut turn_id_seen := false
	mut started_at_ms := i64(0)
	mut started_at_ms_seen := false
	mut namespace := ?string(none)
	mut namespace_seen := false
	mut tool := ''
	mut tool_seen := false
	mut arguments_json := serde_json.Value{}
	mut arguments_seen := false
	mut iter := std_iter.owned_array(input.fields).into_iter()
	for {
		field := iter.next() or { break }
		match field.name {
			'callId' {
				if call_id_seen { return error('duplicate field `callId`') }
				call_id = field_string(field.value)!
				call_id_seen = true
			}
			'turnId' {
				if turn_id_seen { return error('duplicate field `turnId`') }
				turn_id = field_string(field.value)!
				turn_id_seen = true
			}
			'startedAtMs' {
				if started_at_ms_seen { return error('duplicate field `startedAtMs`') }
				started_at_ms = field_i64(field.value)!
				started_at_ms_seen = true
			}
			'namespace' {
				if namespace_seen { return error('duplicate field `namespace`') }
				optional := field_option_string(field.value)!
				namespace = optional.value
				namespace_seen = true
			}
			'tool' {
				if tool_seen { return error('duplicate field `tool`') }
				tool = field_string(field.value)!
				tool_seen = true
			}
			'arguments' {
				if arguments_seen { return error('duplicate field `arguments`') }
				arguments_json = field_json(field.value)!
				arguments_seen = true
			}
			else {}
		}
	}
	if !call_id_seen { return error('missing field `callId`') }
	if !turn_id_seen { return error('missing field `turnId`') }
	if !tool_seen { return error('missing field `tool`') }
	if !arguments_seen { return error('missing field `arguments`') }
	return DynamicToolCallRequest{ call_id: call_id, turn_id: turn_id, started_at_ms: started_at_ms, namespace: namespace, tool: tool, arguments: arguments_json }
}

pub fn DynamicToolResponse.deserialize_json(text &string) !DynamicToolResponse {
	return dynamic_tool_response_from_field(raw_input(text)!)
}

pub fn DynamicToolResponse.from_value(value serde_json.Value) !DynamicToolResponse {
	return dynamic_tool_response_from_field(FieldValue(value))
}

fn dynamic_tool_response_from_field(value FieldValue) !DynamicToolResponse {
	name := 'struct DynamicToolResponse'
	return dynamic_tool_response_from_input(struct_input(value, &name)!)
}

fn dynamic_tool_response_from_input(input StructInput) !DynamicToolResponse {
	if input.is_sequence {
		mut iter := std_iter.owned_array(input.sequence).into_iter()
		type_name := 'DynamicToolResponse'
		content_items_value := iter.next() or { return invalid_length(0, &type_name, 2) }
		content_items := field_content_items(content_items_value)!
		success_value := iter.next() or { return invalid_length(1, &type_name, 2) }
		success := field_bool(success_value)!
		if _ := iter.next() { return error('trailing characters') }
		return DynamicToolResponse{ content_items: content_items, success: success }
	}
	mut content_items := []DynamicToolCallOutputContentItem{}
	mut content_items_seen := false
	mut success := false
	mut success_seen := false
	mut iter := std_iter.owned_array(input.fields).into_iter()
	for {
		field := iter.next() or { break }
		match field.name {
			'contentItems' {
				if content_items_seen { return error('duplicate field `contentItems`') }
				content_items = field_content_items(field.value)!
				content_items_seen = true
			}
			'success' {
				if success_seen { return error('duplicate field `success`') }
				success = field_bool(field.value)!
				success_seen = true
			}
			else {}
		}
	}
	if !content_items_seen { return error('missing field `contentItems`') }
	if !success_seen { return error('missing field `success`') }
	return DynamicToolResponse{ content_items: content_items, success: success }
}

fn legacy_dynamic_tool_from_field(value FieldValue) !LegacyDynamicToolSpec {
	name := 'struct LegacyDynamicToolSpec'
	return legacy_dynamic_tool_from_input(struct_input(value, &name)!)
}

fn legacy_dynamic_tool_from_input(input StructInput) !LegacyDynamicToolSpec {
	if input.is_sequence {
		mut iter := std_iter.owned_array(input.sequence).into_iter()
		type_name := 'LegacyDynamicToolSpec'
		namespace_value := iter.next() or { return invalid_length(0, &type_name, 6) }
		namespace_option := field_option_string(namespace_value)!
		namespace := namespace_option.value
		name_value := iter.next() or { return invalid_length(1, &type_name, 6) }
		name := field_string(name_value)!
		description_value := iter.next() or { return invalid_length(2, &type_name, 6) }
		description := field_string(description_value)!
		input_schema_value := iter.next() or { return invalid_length(3, &type_name, 6) }
		input_schema := field_json(input_schema_value)!
		defer_loading_value := iter.next() or { return invalid_length(4, &type_name, 6) }
		defer_loading_option := field_option_bool(defer_loading_value)!
		defer_loading := defer_loading_option.value
		expose_to_context_value := iter.next() or { return invalid_length(5, &type_name, 6) }
		expose_to_context_option := field_option_bool(expose_to_context_value)!
		expose_to_context := expose_to_context_option.value
		if _ := iter.next() { return error('trailing characters') }
		return LegacyDynamicToolSpec{ namespace: namespace, name: name, description: description, input_schema: input_schema, defer_loading: defer_loading, expose_to_context: expose_to_context }
	}
	mut namespace := ?string(none)
	mut namespace_seen := false
	mut name := ''
	mut name_seen := false
	mut description := ''
	mut description_seen := false
	mut input_schema := serde_json.Value{}
	mut input_schema_seen := false
	mut defer_loading := ?bool(none)
	mut defer_loading_seen := false
	mut expose_to_context := ?bool(none)
	mut expose_to_context_seen := false
	mut iter := std_iter.owned_array(input.fields).into_iter()
	for {
		field := iter.next() or { break }
		match field.name {
			'namespace' {
				if namespace_seen { return error('duplicate field `namespace`') }
				optional := field_option_string(field.value)!
				namespace = optional.value
				namespace_seen = true
			}
			'name' {
				if name_seen { return error('duplicate field `name`') }
				name = field_string(field.value)!
				name_seen = true
			}
			'description' {
				if description_seen { return error('duplicate field `description`') }
				description = field_string(field.value)!
				description_seen = true
			}
			'inputSchema' {
				if input_schema_seen { return error('duplicate field `inputSchema`') }
				input_schema = field_json(field.value)!
				input_schema_seen = true
			}
			'deferLoading' {
				if defer_loading_seen { return error('duplicate field `deferLoading`') }
				optional := field_option_bool(field.value)!
				defer_loading = optional.value
				defer_loading_seen = true
			}
			'exposeToContext' {
				if expose_to_context_seen { return error('duplicate field `exposeToContext`') }
				optional := field_option_bool(field.value)!
				expose_to_context = optional.value
				expose_to_context_seen = true
			}
			else {}
		}
	}
	if !name_seen { return error('missing field `name`') }
	if !description_seen { return error('missing field `description`') }
	if !input_schema_seen { return error('missing field `inputSchema`') }
	return LegacyDynamicToolSpec{ namespace: namespace, name: name, description: description, input_schema: input_schema, defer_loading: defer_loading, expose_to_context: expose_to_context }
}
