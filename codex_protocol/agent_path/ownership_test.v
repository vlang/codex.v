module agent_path

import json2

fn owned(text string) string {
	$if ownership ? {
		return text.to_owned()
	}
	return text.clone()
}

struct RecordedHash {
mut:
	fields []string
}

fn (mut state RecordedHash) write_str(value &string) {
	state.fields << value.clone()
}

struct RecordedDebug {
mut:
	fields []string
	fail   bool
}

fn (mut formatter RecordedDebug) debug_tuple_field1_finish(type_name &string, value &string) ! {
	if formatter.fail { return error('formatter failed') }
	formatter.fields << type_name.clone()
	formatter.fields << value.clone()
}

fn (mut formatter RecordedDebug) write_str(value &string) ! {
	if formatter.fail { return error('formatter failed') }
	formatter.fields << value.clone()
}

struct NestedPath {
	path AgentPath
}

// These checks exercise V's trait/borrow/codec mappings, in addition to all
// five original source tests in agent_path_test.v.
fn test_borrowed_path_methods_and_traits_retain_heap_owners() {
	text := owned('/root/researcher')
	path := AgentPath.from_str(&text) or { panic(err) }
	other := path.clone()
	agent_name := owned('worker_7')
	absolute := owned('/morpheus')
	for _ in 0 .. 2 {
		assert *path.as_str() == text
		assert *path.as_ref() == text
		assert *path.deref() == text
		assert path.str() == text
		assert path.name() == 'researcher'
		assert path == other
		assert path.cmp(&other) == 0
		assert path.partial_cmp(&other) or { panic('total ordering must be present') } == 0
		child := path.join(&agent_name) or { panic(err) }
		assert child.str() == '/root/researcher/worker_7'
		assert path < child
		assert path.cmp(&child) == -1
		assert child.cmp(&path) == 1
		assert path.resolve(&agent_name) or { panic(err) } == child
		assert path.resolve(&absolute) or { panic(err) } == AgentPath.morpheus()
		mut state := RecordedHash{}
		path.hash(mut state)
		assert state.fields == ['/root/researcher']
		mut formatter := RecordedDebug{}
		path.debug_fmt(mut formatter) or { panic(err) }
		assert formatter.fields == ['AgentPath', '/root/researcher']
		mut display := RecordedDebug{}
		path.display_fmt(mut display) or { panic(err) }
		assert display.fields == ['/root/researcher']
	}
	assert text == '/root/researcher'
	assert agent_name == 'worker_7'
	assert absolute == '/morpheus'
	assert other.str() == '/root/researcher'
	assert path.clone().into_string() == '/root/researcher'
	mut failing := RecordedDebug{ fail: true }
	if _ := path.debug_fmt(mut failing) {
		assert false
	} else {
		assert err.msg() == 'formatter failed'
	}
	if _ := path.display_fmt(mut failing) {
		assert false
	} else {
		assert err.msg() == 'formatter failed'
	}
	assert path.str() == text
}

fn test_serde_converts_to_string_and_validates_the_owned_string() {
	encoded := owned('"/root/worker_7"')
	for _ in 0 .. 2 {
		path := AgentPath.deserialize_json(&encoded) or { panic(err) }
		assert path.serialize_json() or { panic(err) } == encoded
		assert json2.encode(NestedPath{ path: path.clone() }) == '{"path":"/root/worker_7"}'
		assert path.str() == '/root/worker_7'
	}
	assert encoded == '"/root/worker_7"'
	escaped := '"\\u002froot\\u002fworker_7"'
	assert AgentPath.deserialize_json(&escaped) or { panic(err) } ==
		AgentPath.from_string(owned('/root/worker_7')) or { panic(err) }
	for invalid in ['null', 'false', '7', '[]', '{}', '{"value":"/root"}', '"/root/BadName"',
		'"/morpheus/child"'] {
		if _ := AgentPath.deserialize_json(&invalid) {
			assert false, invalid
		}
	}
}

fn test_validation_preserves_branch_order_and_reserved_names() {
	path := AgentPath.root()
	for name, expected in {
		'':     'agent_name must not be empty'
		'root': 'agent_name `root` is reserved'
		'.':    'agent_name `.` is reserved'
		'..':   'agent_name `..` is reserved'
		'a/b':  'agent_name must not contain `/`'
		'é':    'agent_name must use only lowercase letters, digits, and underscores'
	} {
		if _ := path.join(&name) {
			assert false, name
		} else {
			assert err.msg() == expected
		}
	}
	for text, expected in {
		'':             'absolute agent paths must start with `/root` or be `/morpheus`'
		'/':            'absolute agent paths must start with `/root` or be `/morpheus`'
		'/root/':       'absolute agent path must not end with `/`'
		'/root//child': 'agent_name must not be empty'
		'/root/root':   'agent_name `root` is reserved'
	} {
		if _ := AgentPath.try_from_str(&text) {
			assert false, text
		} else {
			assert err.msg() == expected
		}
	}
	for reference, expected in {
		'':              'agent path must not be empty'
		'child/':        'relative agent path must not end with `/`'
		'child//worker': 'agent_name must not be empty'
	} {
		if _ := path.resolve(&reference) {
			assert false, reference
		} else {
			assert err.msg() == expected
		}
	}
	root_reference := owned('/root')
	assert path.resolve(&root_reference) or { panic(err) } == path
	assert root_reference == '/root'
}
