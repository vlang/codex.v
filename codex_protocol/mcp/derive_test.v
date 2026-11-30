module mcp

// These recording formatters exercise the V generic dispatch used for Rust's
// derived Hash/Debug and Display. They do not replace production formatters.
struct HashRecorder {
mut:
	writes []string
}

fn (mut recorder HashRecorder) write_isize(value isize) {
	recorder.writes << 'tag:${value}'
}

fn (mut recorder HashRecorder) write_i64(value i64) {
	recorder.writes << 'i64:${value}'
}

fn (mut recorder HashRecorder) write_str(value &string) {
	recorder.writes << 'str:${*value}'
}

@[heap]
struct DebugState {
mut:
	writes []string
	fail   bool
}

struct DebugRecorder {
mut:
	state &DebugState
}

struct DebugBuilder {
mut:
	state &DebugState
}

fn (mut formatter DebugRecorder) write_str(value &string) ! {
	formatter.state.writes << value.clone()
	if formatter.state.fail { return error('formatter failure') }
}

fn (mut formatter DebugRecorder) display_i64(value i64) ! {
	formatter.state.writes << value.str()
	if formatter.state.fail { return error('formatter failure') }
}

fn (mut formatter DebugRecorder) debug_struct(name &string) DebugBuilder {
	formatter.state.writes << name.clone()
	return DebugBuilder{ state: formatter.state }
}

fn (mut builder DebugBuilder) field[T](name &string, value &T) {
	builder.state.writes << name.clone()
}

fn (mut builder DebugBuilder) finish() ! {
	if builder.state.fail { return error('formatter failure') }
}

fn (mut formatter DebugRecorder) debug_tuple_field1_finish[T](name &string, value &T) ! {
	formatter.state.writes << name.clone()
	if formatter.state.fail { return error('formatter failure') }
}

fn (mut formatter DebugRecorder) debug_struct_field1_finish[A](name &string, name_a &string, a &A) ! {
	formatter.state.writes << [name.clone(), name_a.clone()]
	if formatter.state.fail { return error('formatter failure') }
}

fn (mut formatter DebugRecorder) debug_struct_field3_finish[A, B, C](name &string, name_a &string, a &A, name_b &string, b &B, name_c &string, c &C) ! {
	formatter.state.writes << [name.clone(), name_a.clone(), name_b.clone(), name_c.clone()]
	if formatter.state.fail { return error('formatter failure') }
}

fn (mut formatter DebugRecorder) debug_struct_field4_finish[A, B, C, D](name &string, name_a &string, a &A, name_b &string, b &B, name_c &string, c &C, name_d &string, d &D) ! {
	formatter.state.writes << [name.clone(), name_a.clone(), name_b.clone(), name_c.clone(),
		name_d.clone()]
	if formatter.state.fail { return error('formatter failure') }
}

fn test_request_hash_debug_and_display_dispatch_preserve_variants_and_errors() {
	string_id := RequestId.string('42')
	integer_id := RequestId.integer(42)
	mut hasher := HashRecorder{}
	string_id.hash(mut hasher)
	integer_id.hash(mut hasher)
	assert hasher.writes == ['tag:0', 'str:42', 'tag:1', 'i64:42']
	mut recorder := DebugRecorder{ state: &DebugState{} }
	string_id.debug_fmt(mut recorder) or { panic(err) }
	integer_id.debug_fmt(mut recorder) or { panic(err) }
	string_id.display_fmt(mut recorder) or { panic(err) }
	integer_id.display_fmt(mut recorder) or { panic(err) }
	assert recorder.state.writes == ['String', 'Integer', '42', '42']
	recorder.state.fail = true
	if _ := string_id.display_fmt(mut recorder) {
		assert false
	} else {
		assert err.msg() == 'formatter failure'
	}
}

fn test_struct_debug_derive_dispatches_original_names_and_fields() {
	mut recorder := DebugRecorder{ state: &DebugState{} }
	Tool{}.debug_fmt(mut recorder) or { panic(err) }
	assert recorder.state.writes == ['Tool', 'name', 'title', 'description', 'input_schema',
		'output_schema', 'annotations', 'icons', 'meta']
	recorder.state.writes.clear()
	Resource{}.debug_fmt(mut recorder) or { panic(err) }
	assert recorder.state.writes == ['Resource', 'annotations', 'description', 'mime_type', 'name',
		'size', 'title', 'uri', 'icons', 'meta']
	recorder.state.writes.clear()
	ResourceTemplate{}.debug_fmt(mut recorder) or { panic(err) }
	assert recorder.state.writes == ['ResourceTemplate', 'annotations', 'uri_template', 'name',
		'title', 'description', 'mime_type']
	recorder.state.writes.clear()
	McpServerInfo{}.debug_fmt(mut recorder) or { panic(err) }
	assert recorder.state.writes == ['McpServerInfo', 'name', 'title', 'version', 'description',
		'icons', 'website_url']
	recorder.state.writes.clear()
	McpResourceOrigin{}.debug_fmt(mut recorder) or { panic(err) }
	assert recorder.state.writes == ['McpResourceOrigin', 'call_id', 'turn_id', 'tool', 'connector_id',
		'link_id', 'uri', 'ambiguous_account']
	recorder.state.writes.clear()
	McpResourceOriginCheckpoint{}.debug_fmt(mut recorder) or { panic(err) }
	assert recorder.state.writes == ['McpResourceOriginCheckpoint', 'origins', 'turns',
		'current_turn_id']
	recorder.state.writes.clear()
	CallToolResult{}.debug_fmt(mut recorder) or { panic(err) }
	assert recorder.state.writes == ['CallToolResult', 'content', 'structured_content', 'is_error',
		'meta']
	recorder.state.writes.clear()
	ResourceContent.from_variant(ResourceContentText{}).debug_fmt(mut recorder) or { panic(err) }
	assert recorder.state.writes == ['Text', 'uri', 'mime_type', 'text', 'meta']
	recorder.state.writes.clear()
	ResourceContent.from_variant(ResourceContentBlob{}).debug_fmt(mut recorder) or { panic(err) }
	assert recorder.state.writes == ['Blob', 'uri', 'mime_type', 'blob', 'meta']
	recorder.state.writes.clear()
	ClientMcpExtensions{}.debug_fmt(mut recorder) or { panic(err) }
	assert recorder.state.writes == ['ClientMcpExtensions', 'extensions']
	recorder.state.writes.clear()
	McpServerConnectionStatus.authentication_required.debug_fmt(mut recorder) or { panic(err) }
	assert recorder.state.writes == ['AuthenticationRequired']
	ToolSerde{}.debug_fmt(mut recorder) or { panic(err) }
	ResourceSerde{}.debug_fmt(mut recorder) or { panic(err) }
	ResourceTemplateSerde{}.debug_fmt(mut recorder) or { panic(err) }
	recorder.state.fail = true
	if _ := Tool{}.debug_fmt(mut recorder) {
		assert false
	} else {
		assert err.msg() == 'formatter failure'
	}
}
