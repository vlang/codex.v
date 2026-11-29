module agent_path

// The five tests below translate every test in protocol/src/agent_path.rs.
fn test_root_has_expected_name() {
	path := AgentPath.root()
	assert *path.as_str() == root
	assert path.name() == 'root'
	assert path.is_root()
}

fn test_morpheus_has_expected_name() {
	path := AgentPath.morpheus()
	assert *path.as_str() == morpheus
	assert path.name() == 'morpheus'
	assert !path.is_root()
}

fn test_join_builds_child_paths() {
	path := AgentPath.root()
	agent_name := 'researcher'
	child := path.join(&agent_name) or { panic('child path: ${err}') }
	assert *child.as_str() == '/root/researcher'
	assert child.name() == 'researcher'
}

fn test_resolve_supports_relative_and_absolute_references() {
	current_text := '/root/researcher'
	current := AgentPath.try_from_str(&current_text) or { panic('path: ${err}') }
	worker := 'worker'
	worker_path := '/root/researcher/worker'
	assert current.resolve(&worker) or { panic('relative path: ${err}') } ==
		AgentPath.try_from_str(&worker_path) or { panic('path: ${err}') }
	other_path := '/root/other'
	assert current.resolve(&other_path) or { panic('absolute path: ${err}') } ==
		AgentPath.try_from_str(&other_path) or { panic('path: ${err}') }
}

fn test_invalid_names_and_paths_are_rejected() {
	path := AgentPath.root()
	bad_name := 'BadName'
	if _ := path.join(&bad_name) {
		assert false
	} else {
		assert err.msg() == 'agent_name must use only lowercase letters, digits, and underscores'
	}
	bad_path := '/not-root'
	if _ := AgentPath.try_from_str(&bad_path) {
		assert false
	} else {
		assert err.msg() == 'absolute agent paths must start with `/root` or be `/morpheus`'
	}
	sibling := '../sibling'
	if _ := path.resolve(&sibling) {
		assert false
	} else {
		assert err.msg() == 'agent_name `..` is reserved'
	}
}
