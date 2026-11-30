module mcp

import serde_json

// Original tests from protocol/src/mcp.rs. Test setup and assertions retain
// the source's cases and values; explicit owned constructors replace json!.
struct ToolNamespaceCase {
	name      string
	namespace ?string
	expected  bool
}

fn test_node_repl_backed_tool_recognizes_namespaces_and_legacy_names() {
	for testcase in [
		ToolNamespaceCase{'read_file', 'mcp__node_repl', true},
		ToolNamespaceCase{'read_file', 'mcp__node_repl__', true},
		ToolNamespaceCase{'read_file', 'node_repl', true},
		ToolNamespaceCase{'read_file', 'node_repl__', true},
		ToolNamespaceCase{'read_file', 'mcp__cua_repl', true},
		ToolNamespaceCase{'read_file', 'mcp__cua_repl__', true},
		ToolNamespaceCase{'read_file', 'cua_repl', true},
		ToolNamespaceCase{'read_file', 'cua_repl__', true},
		ToolNamespaceCase{'read_file', 'node_repl_', false},
		ToolNamespaceCase{'read_file', 'cua_repl_', false},
		ToolNamespaceCase{'read_file', 'mcp__node_repl____', false},
		ToolNamespaceCase{'read_file', 'mcp__cua_repl____', false},
		ToolNamespaceCase{'mcp__node_repl__js', none, true},
		ToolNamespaceCase{'node_repl__js', none, true},
		ToolNamespaceCase{'mcp__cua_repl__js', none, true},
		ToolNamespaceCase{'cua_repl__js', none, true},
		ToolNamespaceCase{'mcp__node_repl__js', 'other', false},
		ToolNamespaceCase{'mcp__cua_repl__js', 'other', false},
		ToolNamespaceCase{'mcp__node_repl_other__js', none, false},
		ToolNamespaceCase{'mcp__cua_repl_other__js', none, false},
	] {
		if namespace := testcase.namespace {
			assert is_node_repl_backed_tool(&testcase.name, BorrowedNamespace{ has_value: true, value: &namespace }) == testcase.expected, 'tool ${testcase.name} in namespace ${namespace}'
		} else {
			assert is_node_repl_backed_tool(&testcase.name, BorrowedNamespace{}) == testcase.expected, 'tool ${testcase.name} in namespace None'
		}
	}
}

fn test_client_mcp_extensions_for_mcp_servers_excludes_client_only_extensions() {
	openai_form_settings := serde_json.Value.object({
		'version': serde_json.Value.from_number(serde_json.Number.from_i64(1))
	})
	app_ui_settings := serde_json.Value.object({
		'mimeTypes': serde_json.Value.array_value([serde_json.Value.string('text/html')])
	})
	future_server_extension_settings := serde_json.Value.object({
		'version': serde_json.Value.from_number(serde_json.Number.from_i64(2))
	})
	extensions := ClientMcpExtensions.new([
		McpExtensionEntry{ id: openai_form_extension_id.clone(), settings: openai_form_settings.clone() },
		McpExtensionEntry{ id: mcp_app_ui_extension_id.clone(), settings: app_ui_settings.clone() },
		McpExtensionEntry{ id: openai_standard_form_input_extension_id.clone(), settings: serde_json.Value.object(map[string]serde_json.Value{}) },
		McpExtensionEntry{ id: 'example/future-server-extension', settings: future_server_extension_settings.clone() },
	])
	assert extensions.for_mcp_servers() == ClientMcpExtensions.new([
		McpExtensionEntry{ id: openai_form_extension_id.clone(), settings: openai_form_settings },
		McpExtensionEntry{ id: mcp_app_ui_extension_id.clone(), settings: app_ui_settings },
		McpExtensionEntry{ id: 'example/future-server-extension', settings: future_server_extension_settings },
	])
}

fn test_resource_size_deserializes_without_narrowing() {
	resource := serde_json.Value.object({
		'name': serde_json.Value.string('big')
		'uri':  serde_json.Value.string('file:///tmp/big')
		'size': serde_json.Value.from_number(serde_json.Number.from_u64(5_000_000_000))
	})
	parsed := Resource.from_mcp_value(resource) or { panic('should deserialize: ${err}') }
	assert parsed.size == ?i64(5_000_000_000)

	negative_resource := serde_json.Value.object({
		'name': serde_json.Value.string('negative')
		'uri':  serde_json.Value.string('file:///tmp/negative')
		'size': serde_json.Value.from_number(serde_json.Number.from_i64(-1))
	})
	negative_parsed := Resource.from_mcp_value(negative_resource) or { panic('should deserialize: ${err}') }
	assert negative_parsed.size == ?i64(-1)

	too_big_resource := serde_json.Value.object({
		'name': serde_json.Value.string('too_big_for_i64')
		'uri':  serde_json.Value.string('file:///tmp/too_big_for_i64')
		'size': serde_json.Value.from_number(serde_json.Number.from_u64(18446744073709551615))
	})
	too_big_parsed := Resource.from_mcp_value(too_big_resource) or { panic('should deserialize: ${err}') }
	assert too_big_parsed.size == none
}
