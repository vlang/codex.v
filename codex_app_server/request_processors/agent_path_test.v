module request_processors

// The enclosing source SessionSource deserialization rejects an invalid
// AgentPath and follows summary_from_state_db_metadata's Unknown fallback.
fn test_state_db_source_uses_agent_path_validation() {
	mut valid := '{"sub_agent":{"thread_spawn":{"parent_thread_id":"ad7f0408-99b8-4f6e-a46f-bd0eec433370","depth":1,"agent_path":"/root/worker"}}}'
	mut invalid := '{"sub_agent":{"thread_spawn":{"parent_thread_id":"ad7f0408-99b8-4f6e-a46f-bd0eec433370","depth":1,"agent_path":"/root/BadName"}}}'
	$if ownership ? {
		valid = valid.to_owned()
		invalid = invalid.to_owned()
	}
	for _ in 0 .. 2 {
		source := decode_state_db_session_source(&valid)
		assert source.source_kind == .sub_agent
		owned_path := source.get_agent_path() or { panic('missing cloned agent path') }
		assert owned_path.str() == '/root/worker'
		assert source.get_agent_path() or { panic('source path moved') } == owned_path
		// Inspect the original owned payload only after borrowing the source twice.
		// Explicit branches retain the optional owner through both nested bindings.
		if subagent := source.sub_agent {
			if path := subagent.agent_path {
				assert *path.as_str() == '/root/worker'
			} else {
				panic('missing agent path')
			}
		} else {
			panic('missing source')
		}
		assert decode_state_db_session_source(&invalid).source_kind == .unknown
	}
	assert valid.contains('"agent_path":"/root/worker"')
	assert invalid.contains('"agent_path":"/root/BadName"')
}
