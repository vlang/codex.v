module mcp

import serde_json
import x.json2 as json

fn test_request_id_untagged_variants_and_wire_boundaries() {
	for number in [i64(-9223372036854775807) - 1, -1, 0, 9223372036854775807] {
		id := RequestId.integer(number)
		encoded := id.serialize_json() or { panic(err) }
		assert encoded == number.str()
		assert RequestId.deserialize_json(&encoded) or { panic(err) } == id
		assert id.str() == number.str()
	}
	for text in ['', '01', 'request\n"é'] {
		id := RequestId.string(text.clone())
		encoded := id.serialize_json() or { panic(err) }
		assert RequestId.deserialize_json(&encoded) or { panic(err) } == id
		assert id.str() == text
		assert id.clone() == id
	}
	for text in ['null', 'true', '{}', '[]', '1.0', '1e0', '9223372036854775808', '-9223372036854775809'] {
		if _ := RequestId.deserialize_json(&text) {
			assert false, text
		} else {
			assert err.msg() == 'data did not match any variant of untagged enum RequestId'
		}
	}
	negative_zero := '-0'
	assert RequestId.deserialize_json(&negative_zero) or { panic(err) } == RequestId.integer(0)
	assert RequestId.integer(1) != RequestId.string('1')
}

fn test_status_codecs_preserve_camelcase_and_unit_payload_rule() {
	for pair in [
		StatusCase{.not_started, 'notStarted'},
		StatusCase{.starting, 'starting'},
		StatusCase{.connected, 'connected'},
		StatusCase{.authentication_required, 'authenticationRequired'},
		StatusCase{.failed, 'failed'},
		StatusCase{.cancelled, 'cancelled'},
		StatusCase{.disabled, 'disabled'},
	] {
		encoded := pair.status.serialize_json() or { panic(err) }
		assert encoded == '"${pair.wire}"'
		assert McpServerConnectionStatus.deserialize_json(&encoded) or { panic(err) } == pair.status
		object := '{"${pair.wire}":null}'
		assert McpServerConnectionStatus.deserialize_json(&object) or { panic(err) } == pair.status
	}
	bad := '"authentication_required"'
	if _ := McpServerConnectionStatus.deserialize_json(&bad) {
		assert false
	}
	payload := '{"connected":{}}'
	if _ := McpServerConnectionStatus.deserialize_json(&payload) {
		assert false
	}
}

struct StatusCase {
	status McpServerConnectionStatus
	wire   string
}

fn test_resource_content_text_precedes_blob_and_rejects_sequence() {
	both := '{"uri":"file:///tmp/a","text":"hello","blob":"aGVsbG8=","mimeType":"text/plain","_meta":{"account":1}}'
	content := ResourceContent.deserialize_json(&both) or { panic(err) }
	assert content.variant is ResourceContentText
	encoded := content.serialize_json() or { panic(err) }
	assert encoded == '{"uri":"file:///tmp/a","mimeType":"text/plain","text":"hello","_meta":{"account":1}}'
	assert content.clone() == content
	assert json.encode(content) == encoded
	fallback := '{"uri":"file:///tmp/a","text":10,"blob":"aGVsbG8="}'
	assert (ResourceContent.deserialize_json(&fallback) or { panic(err) }).variant is ResourceContentBlob
	for text in ['["file:///tmp/a",null,"hello",null]', '{}', '{"uri":"x","text":"a","text":"b"}'] {
		if _ := ResourceContent.deserialize_json(&text) {
			assert false, text
		} else {
			assert err.msg() == 'data did not match any variant of untagged enum ResourceContent'
		}
	}
}

fn test_public_struct_codecs_preserve_fields_defaults_and_nested_json() {
	server_text := '{"name":"server","title":null,"version":"1","description":"d","icons":[{"src":"x"}],"websiteUrl":"https://example.test"}'
	server := McpServerInfo.deserialize_json(&server_text) or { panic(err) }
	assert server.serialize_json() or { panic(err) } == server_text
	assert server.clone() == server

	tool_text := '{"name":"call","title":"Title","description":"d","inputSchema":{"type":"object"},"outputSchema":{},"annotations":{"readOnlyHint":true},"icons":[{"src":"x"}],"_meta":{"m":1}}'
	tool := Tool.deserialize_json(&tool_text) or { panic(err) }
	assert tool.serialize_json() or { panic(err) } == tool_text
	assert tool.clone() == tool

	resource_text := '{"annotations":{},"description":"d","mimeType":"text/plain","name":"res","size":5000000000,"title":"Title","uri":"file:///x","icons":[],"_meta":{}}'
	resource := Resource.deserialize_json(&resource_text) or { panic(err) }
	assert resource.serialize_json() or { panic(err) } == resource_text
	assert resource.clone() == resource

	template_text := '{"annotations":{},"uriTemplate":"file:///{path}","name":"template","title":"Title","description":"d","mimeType":"text/plain"}'
	template := ResourceTemplate.deserialize_json(&template_text) or { panic(err) }
	assert template.serialize_json() or { panic(err) } == template_text
	assert template.clone() == template

	result_text := '{"content":[{"type":"text","text":"ok"},17],"structuredContent":{"answer":42},"isError":false,"_meta":{"account":"a"}}'
	result := CallToolResult.deserialize_json(&result_text) or { panic(err) }
	assert result.serialize_json() or { panic(err) } == result_text
	assert result.clone() == result
	assert json.encode(result) == result_text

	origin_text := '{"call_id":"call","turn_id":"turn","tool":"read","connector_id":"connector","link_id":"account","uri":"ui://widget","ambiguous_account":true}'
	origin := McpResourceOrigin.deserialize_json(&origin_text) or { panic(err) }
	assert origin.serialize_json() or { panic(err) } == origin_text
	assert origin.clone() == origin
	checkpoint := McpResourceOriginCheckpoint{ origins: [origin.clone()], turns: ['turn'], current_turn_id: 'turn' }
	encoded := checkpoint.serialize_json() or { panic(err) }
	assert McpResourceOriginCheckpoint.deserialize_json(&encoded) or { panic(err) } == checkpoint
	assert checkpoint.clone() == checkpoint
	assert McpResourceOriginCheckpoint.default().serialize_json() or { panic(err) } == '{"origins":[],"turns":[]}'
}

fn test_struct_visitors_keep_required_duplicate_and_sequence_rules() {
	for text in ['{"name":"a","name":"b","inputSchema":{}}', '{"name":"a"}'] {
		if _ := Tool.deserialize_json(&text) {
			assert false
		}
	}
	missing := '{"name":"a"}'
	if _ := Tool.deserialize_json(&missing) {
		assert false
	} else {
		assert err.msg() == 'missing field `inputSchema`'
	}
	for text in ['{"name":"a","inputSchema":null,"title":null,"title":"x"}',
		'{"name":"a","inputSchema":null,"icons":{}}'] {
		if _ := Tool.deserialize_json(&text) {
			assert false
		}
	}
	unknown := '{"name":"a","inputSchema":null,"ignored":1e999}'
	assert (Tool.deserialize_json(&unknown) or { panic(err) }).name == 'a'
	minimal_server := '{"name":"a","version":"1"}'
	server := McpServerInfo.deserialize_json(&minimal_server) or { panic(err) }
	assert server.serialize_json() or { panic(err) } == '{"name":"a","title":null,"version":"1","description":null,"icons":null,"websiteUrl":null}'
	for text in ['["a",null,"1"]', '["a"]'] {
		if _ := McpServerInfo.deserialize_json(&text) {
			assert false
		}
	}
	sequence := '["a",null,null,{}]'
	assert (Tool.deserialize_json(&sequence) or { panic(err) }).name == 'a'
	result_sequence := '[[]]'
	assert (CallToolResult.deserialize_json(&result_sequence) or { panic(err) }).content.len == 0
	bad_size := '{"name":"r","uri":"u","size":1.5}'
	if _ := Resource.deserialize_json(&bad_size) {
		assert false
	}
}

fn test_private_mcp_adapters_keep_aliases_and_lossy_numeric_contract() {
	tool_text := '{"name":"a","input_schema":{"type":"object"},"output_schema":{},"icons":[{}],"_meta":{}}'
	tool := Tool.from_mcp_value(serde_json.from_str(&tool_text) or { panic(err) }) or { panic(err) }
	assert tool.input_schema.to_string() == '{"type":"object"}'
	minimal := '{"name":"minimal"}'
	assert (Tool.from_mcp_value(serde_json.from_str(&minimal) or { panic(err) }) or { panic(err) }).input_schema.is_null()
	duplicate := '{"name":"a","inputSchema":{},"input_schema":{}}'
	if _ := Tool.from_mcp_value(serde_json.from_str(&duplicate) or { panic(err) }) {
		assert false
	} else {
		assert err.msg() == 'duplicate field `inputSchema`'
	}
	resource_text := '{"name":"r","uri":"u","mime_type":"text/plain","size":1.5}'
	resource := Resource.from_mcp_value(serde_json.from_str(&resource_text) or { panic(err) }) or { panic(err) }
	assert resource.mime_type == ?string('text/plain')
	assert resource.size == none
	bad_size := '{"name":"r","uri":"u","size":"5"}'
	if _ := Resource.from_mcp_value(serde_json.from_str(&bad_size) or { panic(err) }) {
		assert false
	}
	template_text := '{"uri_template":"file:///{x}","name":"t","mime_type":"text/plain"}'
	template := ResourceTemplate.from_mcp_value(serde_json.from_str(&template_text) or { panic(err) }) or { panic(err) }
	assert template.uri_template == 'file:///{x}'
	assert template.mime_type == ?string('text/plain')
	sequence := '["a"]'
	assert (Tool.from_mcp_value(serde_json.from_str(&sequence) or { panic(err) }) or { panic(err) }).name == 'a'
}
