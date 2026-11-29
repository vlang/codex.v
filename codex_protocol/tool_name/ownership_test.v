module tool_name

struct RecordedHash {
mut:
	writes []string
}

fn (mut state RecordedHash) write_str(value &string) {
	state.writes << 'str:${*value}'
}

fn (mut state RecordedHash) write_isize(value isize) {
	state.writes << 'isize:${value}'
}

struct RecordedDebug {
mut:
	fields []string
	fail   bool
}

fn (mut formatter RecordedDebug) debug_struct_field2_finish(type_name &string, first_name &string, first &string, second_name &string, second &BorrowedNamespace) ! {
	if formatter.fail { return error('formatter failed') }
	formatter.fields << type_name.clone()
	formatter.fields << first_name.clone()
	formatter.fields << first.clone()
	formatter.fields << second_name.clone()
	if namespace := second.owner.namespace {
		formatter.fields << 'Some:${namespace}'
	} else {
		formatter.fields << 'None'
	}
}

fn owned(text string) string {
	$if ownership ? {
		return text.to_owned()
	}
	return text.clone()
}

fn test_borrowed_traits_retain_string_owners() {
	name := owned('read')
	tool := ToolName.from_str(&name)
	namespaced := ToolName.namespaced(owned('functions'), owned('read'))
	cloned := namespaced.clone()
	for _ in 0 .. 2 {
		assert namespaced.is_default_namespace()
		assert namespaced.str() == 'read'
		assert namespaced == cloned
		assert namespaced.cmp(&tool) == -1
		assert namespaced.serialize_json() or { panic(err) } == '{"name":"read","namespace":"functions"}'
		mut hash := RecordedHash{}
		namespaced.hash(mut hash)
		assert hash.writes == ['str:read', 'isize:1', 'str:functions']
		mut formatter := RecordedDebug{}
		namespaced.debug_fmt(mut formatter) or { panic(err) }
		assert formatter.fields == ['ToolName', 'name', 'read', 'namespace', 'Some:functions']
	}
	assert name == 'read'
	assert tool.name == 'read'
	assert namespaced.name == 'read'
	assert namespaced.namespace or { panic('namespace disappeared') } == 'functions'
	assert cloned == namespaced
}

fn test_none_and_empty_namespace_have_distinct_hash_and_debug_inputs() {
	plain := ToolName.from_string(owned('read'))
	empty := ToolName.new(owned(''), owned('read'))
	mut plain_hash := RecordedHash{}
	plain.hash(mut plain_hash)
	assert plain_hash.writes == ['str:read', 'isize:0']
	mut empty_hash := RecordedHash{}
	empty.hash(mut empty_hash)
	assert empty_hash.writes == ['str:read', 'isize:1', 'str:']
	mut formatter := RecordedDebug{}
	plain.debug_fmt(mut formatter) or { panic(err) }
	assert formatter.fields == ['ToolName', 'name', 'read', 'namespace', 'None']
	mut failing := RecordedDebug{ fail: true }
	plain.debug_fmt(mut failing) or {
		assert err.msg() == 'formatter failed'
		assert plain.name == 'read'
		assert empty.name == 'read'
		return
	}
	assert false
}
