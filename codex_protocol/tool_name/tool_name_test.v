module tool_name

// tool_name.rs has no source tests. These checks exercise the V mappings of its
// consuming constructors, tuple ordering, serde derives and borrowed traits.
fn test_namespace_constructors_and_consuming_default() {
	plain := ToolName.plain('read')
	empty := ToolName.new('', 'read')
	defaulted := ToolName.namespaced('functions', 'read')
	namespaced := ToolName.namespaced('mcp.server.', 'read')
	assert plain.is_default_namespace()
	assert empty.is_default_namespace()
	assert defaulted.is_default_namespace()
	assert !namespaced.is_default_namespace()
	assert plain.str() == 'read'
	assert empty.str() == 'read'
	assert defaulted.str() == 'read'
	assert namespaced.str() == 'mcp.server.read'
	assert plain.clone().with_default_namespace() == defaulted
	assert empty.clone().with_default_namespace() == defaulted
	assert defaulted.clone().with_default_namespace() == defaulted
	assert namespaced.clone().with_default_namespace() == namespaced
	assert plain != empty
	assert empty != defaulted
}

fn test_ordering_preserves_namespace_split() {
	plain := ToolName.plain('a')
	present := ToolName.namespaced('a', '')
	present_later := ToolName.namespaced('a', 'z')
	empty := ToolName.namespaced('', 'z')
	defaulted := ToolName.namespaced('functions', 'a')
	later := ToolName.plain('z')
	assert empty < plain
	assert plain < present
	assert present < present_later
	assert present_later < defaulted
	assert defaulted < later
	assert plain.cmp(&plain) == 0
	assert plain.partial_cmp(&present) or { panic('total ordering must be present') } == -1
	assert present.cmp(&plain) == 1
	assert plain.str() == present.str()
	assert plain != present
}

fn test_serde_preserves_optional_namespace_and_field_order() {
	for encoded in ['{"name":"read"}', '{"name":"read","namespace":null}', '["read",null]'] {
		tool := ToolName.deserialize_json(&encoded) or { panic(err) }
		assert tool == ToolName.plain('read')
		assert tool.serialize_json() or { panic(err) } == '{"name":"read","namespace":null}'
	}
	for encoded in ['{"namespace":"","name":"read"}', '["read",""]'] {
		tool := ToolName.deserialize_json(&encoded) or { panic(err) }
		assert tool == ToolName.namespaced('', 'read')
		assert tool.serialize_json() or { panic(err) } == '{"name":"read","namespace":""}'
	}
	encoded := '{"unknown":1e999,"name":"read","ignored":{"x":"\\ud800"}}'
	assert ToolName.deserialize_json(&encoded) or { panic(err) } == ToolName.plain('read')
}

fn test_serde_rejects_duplicates_wrong_types_and_incomplete_sequences() {
	for encoded in [
		'{}',
		'{"name":null}',
		'{"name":1}',
		'{"name":"read","namespace":1}',
		'{"name":"read","name":"write"}',
		'{"name":"read","namespace":null,"namespace":null}',
		'{"name":"read","namespace":"\\ud800"}',
		'[]',
		'["read"]',
		'["read",false]',
		'["read",null,1]',
	] {
		if _ := ToolName.deserialize_json(&encoded) {
			assert false, encoded
		}
	}
	encoded := '{"name":"read","name":1e999}'
	ToolName.deserialize_json(&encoded) or {
		assert err.msg() == 'duplicate field `name`'
		return
	}
	assert false
}
