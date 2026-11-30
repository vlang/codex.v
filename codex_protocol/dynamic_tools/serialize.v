module dynamic_tools

import serde_json

// Expansions of serde_derive 1.0.228's Serialize implementation. Field order,
// internal tags, camelCase renames, and deferLoading's omission follow Rust.
pub fn (tool &DynamicToolSpec) serialize_json() !string {
	return match tool.kind {
		.function { serialize_function_tagged(&tool.function) }
		.namespace {
			body := tool.namespace.serialize_json()!
			'{"type":"namespace",' + body[1..]
		}
	}
}

pub fn (tool &DynamicToolFunctionSpec) serialize_json() !string {
	mut result := '{"name":${serde_json.quote_string(&tool.name)},"description":${serde_json.quote_string(&tool.description)},"inputSchema":${tool.input_schema.serialize_json()!}'
	if tool.defer_loading { result += ',"deferLoading":true' }
	return result + '}'
}

fn serialize_function_tagged(tool &DynamicToolFunctionSpec) !string {
	body := tool.serialize_json()!
	return '{"type":"function",' + body[1..]
}

pub fn (namespace &DynamicToolNamespaceSpec) serialize_json() !string {
	mut tools := []string{cap: namespace.tools.len}
	for index in 0 .. namespace.tools.len {
		tools << namespace.tools[index].serialize_json()!
	}
	return '{"name":${serde_json.quote_string(&namespace.name)},"description":${serde_json.quote_string(&namespace.description)},"tools":[' + tools.join(',') + ']}'
}

pub fn (tool &DynamicToolNamespaceTool) serialize_json() !string {
	return serialize_function_tagged(&tool.function)
}

pub fn (request &DynamicToolCallRequest) serialize_json() !string {
	mut namespace := 'null'
	if value := request.namespace { namespace = serde_json.quote_string(&value) }
	return '{"callId":${serde_json.quote_string(&request.call_id)},"turnId":${serde_json.quote_string(&request.turn_id)},"startedAtMs":${request.started_at_ms},"namespace":${namespace},"tool":${serde_json.quote_string(&request.tool)},"arguments":${request.arguments.serialize_json()!}}'
}

pub fn (response &DynamicToolResponse) serialize_json() !string {
	mut items := []string{cap: response.content_items.len}
	for index in 0 .. response.content_items.len {
		items << response.content_items[index].serialize_json()!
	}
	return '{"contentItems":[' + items.join(',') + '],"success":${response.success}}'
}

// Concrete hooks preserve the source's names when nested in V's JSON codec.
pub fn (tool &DynamicToolSpec) to_json() string {
	return tool.serialize_json() or { panic(err) }
}

pub fn (tool &DynamicToolFunctionSpec) to_json() string {
	return tool.serialize_json() or { panic(err) }
}

pub fn (namespace &DynamicToolNamespaceSpec) to_json() string {
	return namespace.serialize_json() or { panic(err) }
}

pub fn (tool &DynamicToolNamespaceTool) to_json() string {
	return tool.serialize_json() or { panic(err) }
}

pub fn (request &DynamicToolCallRequest) to_json() string {
	return request.serialize_json() or { panic(err) }
}

pub fn (response &DynamicToolResponse) to_json() string {
	return response.serialize_json() or { panic(err) }
}

pub fn (item &DynamicToolCallOutputContentItem) to_json() string {
	return item.serialize_json() or { panic(err) }
}
