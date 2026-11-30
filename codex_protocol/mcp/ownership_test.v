module mcp

import serde_json

fn mcp_owned(text string) string {
	$if ownership ? {
		return text.to_owned()
	}
	return text.clone()
}

fn test_borrowed_namespace_and_extension_views_keep_original_owners() {
	name := mcp_owned('mcp__node_repl__js')
	namespace := mcp_owned('mcp__cua_repl__')
	view := BorrowedNamespace{ has_value: true, value: &namespace }
	assert is_node_repl_backed_tool(&name, view)
	assert is_node_repl_backed_tool(&name, view)
	assert name == 'mcp__node_repl__js'
	assert namespace == 'mcp__cua_repl__'

	key := mcp_owned('example/extension')
	payload := mcp_owned('{"items":["owned",{"nested":true}]}')
	settings := serde_json.from_str(&payload) or { panic(err) }
	extensions := ClientMcpExtensions.new([McpExtensionEntry{ id: key.clone(), settings: settings.clone() }])
	assert extensions.contains(&key)
	assert extensions.contains(&key)
	first := extensions.get(&key)
	second := extensions.get(&key)
	assert first.has_value && second.has_value
	assert first.value.equals(second.value)
	assert first.value.equals(&settings)
	assert extensions.for_mcp_servers() == extensions
	assert extensions.clone() == extensions
	mut iter := extensions.iter()
	entry := iter.next() or { panic('expected extension') }
	assert entry.id == key
	assert entry.settings.equals(&settings)
	assert iter.next() == none
	assert extensions.get(&key).value.equals(&settings)
	assert payload == '{"items":["owned",{"nested":true}]}'
	assert key == 'example/extension'
}

fn test_extension_collect_retains_last_duplicate_and_missing_lookup() {
	id := mcp_owned('duplicate')
	first := serde_json.Value.string(mcp_owned('first'))
	second := serde_json.Value.string(mcp_owned('second'))
	extensions := ClientMcpExtensions.new([
		McpExtensionEntry{ id: id.clone(), settings: first },
		McpExtensionEntry{ id: id.clone(), settings: second },
	])
	entry := extensions.get(&id)
	assert entry.has_value
	assert entry.value.to_string() == '"second"'
	missing := mcp_owned('missing')
	assert !extensions.contains(&missing)
	assert !extensions.get(&missing).has_value
	assert ClientMcpExtensions.default() == ClientMcpExtensions.new([]McpExtensionEntry{})
}

fn test_owned_adapter_moves_and_derived_clones_preserve_nested_payloads() {
	input := mcp_owned('{"name":"owned-tool","title":"Owned title","description":"owned description","input_schema":{"properties":{"value":{"type":"string"}}},"output_schema":{"type":"object"},"annotations":{"x":"y"},"icons":[{"src":"owned"}],"_meta":{"array":[1,2,3]}}')
	value := serde_json.from_str(&input) or { panic(err) }
	tool := Tool.from_mcp_value(value) or { panic(err) }
	copy := tool.clone()
	assert copy == tool
	first := tool.serialize_json() or { panic(err) }
	second := tool.serialize_json() or { panic(err) }
	assert first == second
	assert copy.serialize_json() or { panic(err) } == first
	assert tool.name == 'owned-tool'
	assert tool.title == ?string('Owned title')
	assert input.contains('owned-tool')

	resource_input := mcp_owned('{"name":"owned-resource","uri":"file:///owned","icons":[{"src":"a"}],"annotations":{"x":1},"description":"desc","mime_type":"text/plain","size":5000000000,"title":"t","_meta":{"m":"v"}}')
	resource := Resource.from_mcp_value(serde_json.from_str(&resource_input) or { panic(err) }) or { panic(err) }
	assert resource.clone() == resource
	assert resource.serialize_json() or { panic(err) } == resource.serialize_json() or { panic(err) }

	template_input := mcp_owned('{"uri_template":"file:///{x}","name":"owned-template","annotations":{"a":1},"title":"t","description":"d","mime_type":"text/plain"}')
	template := ResourceTemplate.from_mcp_value(serde_json.from_str(&template_input) or { panic(err) }) or { panic(err) }
	assert template.clone() == template
	assert template.serialize_json() or { panic(err) } == template.serialize_json() or { panic(err) }
}

fn test_owned_request_ids_and_resource_content_remain_reusable() {
	name := mcp_owned('owned request')
	id := RequestId.string(name)
	assert id.str() == 'owned request'
	assert id.str() == 'owned request'
	assert id.clone() == id
	encoded := id.serialize_json() or { panic(err) }
	assert RequestId.deserialize_json(&encoded) or { panic(err) } == id
	input := mcp_owned('{"uri":"file:///owned","mimeType":"text/plain","text":"owned text","_meta":{"payload":[1,"owned"]}}')
	content := ResourceContent.deserialize_json(&input) or { panic(err) }
	assert content.clone() == content
	assert content.serialize_json() or { panic(err) } == input
	assert content.serialize_json() or { panic(err) } == input
	assert input.contains('owned text')
}
