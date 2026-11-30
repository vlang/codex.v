module dynamic_tools

// Explicit Clone and PartialEq expansions. Owned strings and JSON children
// clone only at the source's Clone boundary; enum operations visit only the
// payload selected by the tag. The source does not derive Eq.
pub fn (tool &DynamicToolSpec) clone() DynamicToolSpec {
	return match tool.kind {
		.function { DynamicToolSpec{ kind: .function, function: tool.function.clone() } }
		.namespace { DynamicToolSpec{ kind: .namespace, namespace: tool.namespace.clone() } }
	}
}

pub fn (tool &DynamicToolFunctionSpec) clone() DynamicToolFunctionSpec {
	return DynamicToolFunctionSpec{
		name:          tool.name.clone()
		description:   tool.description.clone()
		input_schema:  tool.input_schema.clone()
		defer_loading: tool.defer_loading
	}
}

pub fn (namespace &DynamicToolNamespaceSpec) clone() DynamicToolNamespaceSpec {
	mut tools := []DynamicToolNamespaceTool{cap: namespace.tools.len}
	for index in 0 .. namespace.tools.len { tools << namespace.tools[index].clone() }
	return DynamicToolNamespaceSpec{
		name:        namespace.name.clone()
		description: namespace.description.clone()
		tools:       tools
	}
}

pub fn (tool &DynamicToolNamespaceTool) clone() DynamicToolNamespaceTool {
	return DynamicToolNamespaceTool{ function: tool.function.clone() }
}

pub fn (request &DynamicToolCallRequest) clone() DynamicToolCallRequest {
	mut namespace := ?string(none)
	if value := request.namespace { namespace = value.clone() }
	return DynamicToolCallRequest{
		call_id:       request.call_id.clone()
		turn_id:       request.turn_id.clone()
		started_at_ms: request.started_at_ms
		namespace:     namespace
		tool:          request.tool.clone()
		arguments:     request.arguments.clone()
	}
}

pub fn (response &DynamicToolResponse) clone() DynamicToolResponse {
	mut content_items := []DynamicToolCallOutputContentItem{cap: response.content_items.len}
	for index in 0 .. response.content_items.len {
		content_items << response.content_items[index].clone()
	}
	return DynamicToolResponse{ content_items: content_items, success: response.success }
}

pub fn (tool &DynamicToolSpec) equals(other &DynamicToolSpec) bool {
	if tool.kind != other.kind { return false }
	return match tool.kind {
		.function { tool.function.equals(&other.function) }
		.namespace { tool.namespace.equals(&other.namespace) }
	}
}

pub fn (tool &DynamicToolSpec) == (other &DynamicToolSpec) bool {
	return tool.equals(other)
}

pub fn (tool &DynamicToolFunctionSpec) equals(other &DynamicToolFunctionSpec) bool {
	return tool.name == other.name && tool.description == other.description
		&& tool.input_schema.equals(&other.input_schema) && tool.defer_loading == other.defer_loading
}

pub fn (tool &DynamicToolFunctionSpec) == (other &DynamicToolFunctionSpec) bool {
	return tool.equals(other)
}

pub fn (namespace &DynamicToolNamespaceSpec) equals(other &DynamicToolNamespaceSpec) bool {
	if namespace.name != other.name || namespace.description != other.description
		|| namespace.tools.len != other.tools.len {
		return false
	}
	for index in 0 .. namespace.tools.len {
		if !namespace.tools[index].equals(&other.tools[index]) { return false }
	}
	return true
}

pub fn (namespace &DynamicToolNamespaceSpec) == (other &DynamicToolNamespaceSpec) bool {
	return namespace.equals(other)
}

pub fn (tool &DynamicToolNamespaceTool) equals(other &DynamicToolNamespaceTool) bool {
	return tool.function.equals(&other.function)
}

pub fn (tool &DynamicToolNamespaceTool) == (other &DynamicToolNamespaceTool) bool {
	return tool.equals(other)
}

pub fn (request &DynamicToolCallRequest) equals(other &DynamicToolCallRequest) bool {
	if request.call_id != other.call_id || request.turn_id != other.turn_id
		|| request.started_at_ms != other.started_at_ms || request.tool != other.tool
		|| !request.arguments.equals(&other.arguments) {
		return false
	}
	if namespace := request.namespace {
		if other_namespace := other.namespace { return namespace == other_namespace }
		return false
	}
	return other.namespace == none
}

pub fn (request &DynamicToolCallRequest) == (other &DynamicToolCallRequest) bool {
	return request.equals(other)
}

pub fn (response &DynamicToolResponse) equals(other &DynamicToolResponse) bool {
	if response.success != other.success || response.content_items.len != other.content_items.len {
		return false
	}
	for index in 0 .. response.content_items.len {
		if !response.content_items[index].equals(&other.content_items[index]) { return false }
	}
	return true
}

pub fn (response &DynamicToolResponse) == (other &DynamicToolResponse) bool {
	return response.equals(other)
}

pub fn (item &DynamicToolCallOutputContentItem) equals(other &DynamicToolCallOutputContentItem) bool {
	if item.kind != other.kind { return false }
	return match item.kind {
		.input_text { item.text == other.text }
		.input_image { item.image_url == other.image_url }
		.input_audio { item.audio_url == other.audio_url }
	}
}

pub fn (item &DynamicToolCallOutputContentItem) == (other &DynamicToolCallOutputContentItem) bool {
	return item.equals(other)
}

// Rust Debug's builder API preserves field names, declaration order, variant
// names and the caller's formatting/error behavior. V generics express the
// borrowed Debug dispatch without replacing it with JSON or a new formatter.
pub fn (tool &DynamicToolSpec) debug_fmt[F](mut formatter F) ! {
	match tool.kind {
		.function {
			name := 'Function'
			mut builder := formatter.debug_tuple(&name)
			builder.field(&tool.function)
			builder.finish()!
		}
		.namespace {
			name := 'Namespace'
			mut builder := formatter.debug_tuple(&name)
			builder.field(&tool.namespace)
			builder.finish()!
		}
	}
}

pub fn (tool &DynamicToolFunctionSpec) debug_fmt[F](mut formatter F) ! {
	name := 'DynamicToolFunctionSpec'
	name_field := 'name'
	description_field := 'description'
	schema_field := 'input_schema'
	defer_field := 'defer_loading'
	mut builder := formatter.debug_struct(&name)
	builder.field(&name_field, &tool.name)
	builder.field(&description_field, &tool.description)
	builder.field(&schema_field, &tool.input_schema)
	builder.field(&defer_field, &tool.defer_loading)
	builder.finish()!
}

pub fn (namespace &DynamicToolNamespaceSpec) debug_fmt[F](mut formatter F) ! {
	name := 'DynamicToolNamespaceSpec'
	name_field := 'name'
	description_field := 'description'
	tools_field := 'tools'
	mut builder := formatter.debug_struct(&name)
	builder.field(&name_field, &namespace.name)
	builder.field(&description_field, &namespace.description)
	builder.field(&tools_field, &namespace.tools)
	builder.finish()!
}

pub fn (tool &DynamicToolNamespaceTool) debug_fmt[F](mut formatter F) ! {
	name := 'Function'
	mut builder := formatter.debug_tuple(&name)
	builder.field(&tool.function)
	builder.finish()!
}

// V cannot safely construct &?string; this view retains the source owner of
// Debug's borrowed Option<String> without moving or cloning its payload.
pub struct BorrowedCallNamespace {
pub:
	owner &DynamicToolCallRequest
}

pub fn (request &DynamicToolCallRequest) debug_fmt[F](mut formatter F) ! {
	name := 'DynamicToolCallRequest'
	call_id_field := 'call_id'
	turn_id_field := 'turn_id'
	started_field := 'started_at_ms'
	namespace_field := 'namespace'
	tool_field := 'tool'
	arguments_field := 'arguments'
	namespace := BorrowedCallNamespace{ owner: request }
	mut builder := formatter.debug_struct(&name)
	builder.field(&call_id_field, &request.call_id)
	builder.field(&turn_id_field, &request.turn_id)
	builder.field(&started_field, &request.started_at_ms)
	builder.field(&namespace_field, &namespace)
	builder.field(&tool_field, &request.tool)
	builder.field(&arguments_field, &request.arguments)
	builder.finish()!
}

pub fn (response &DynamicToolResponse) debug_fmt[F](mut formatter F) ! {
	name := 'DynamicToolResponse'
	content_field := 'content_items'
	success_field := 'success'
	mut builder := formatter.debug_struct(&name)
	builder.field(&content_field, &response.content_items)
	builder.field(&success_field, &response.success)
	builder.finish()!
}

pub fn (item &DynamicToolCallOutputContentItem) debug_fmt[F](mut formatter F) ! {
	name := match item.kind {
		.input_text { 'InputText' }
		.input_image { 'InputImage' }
		.input_audio { 'InputAudio' }
	}
	mut builder := formatter.debug_struct(&name)
	match item.kind {
		.input_text {
			field_name := 'text'
			builder.field(&field_name, &item.text)
		}
		.input_image {
			field_name := 'image_url'
			builder.field(&field_name, &item.image_url)
		}
		.input_audio {
			field_name := 'audio_url'
			builder.field(&field_name, &item.audio_url)
		}
	}
	builder.finish()!
}
