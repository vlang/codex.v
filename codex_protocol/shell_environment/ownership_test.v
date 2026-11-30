module shell_environment

import codex_protocol.config_types
import std_env
import std_iter

// The source's six ordered policy steps exercised with heap-owned inputs:
// overrides may re-add an ordinary excluded variable; include_only follows
// overrides; thread ID follows include_only; restricted launch context is last.
fn test_policy_steps_retain_borrowed_policy_and_thread_id() {
	exclude_pattern := owned_fixture('DROP_*')
	keep_pattern := owned_fixture('KEEP*')
	key_pattern := owned_fixture('API_KEY')
	readded_pattern := owned_fixture('drop_custom')
	restricted_pattern := owned_fixture('node_repl_auth_token')
	thread_id := owned_fixture('thread-owner')
	policy := config_types.ShellEnvironmentPolicy{
		inherit:                 .all
		ignore_default_excludes: false
		exclude:                 [config_types.EnvironmentVariablePattern.new_case_insensitive(&exclude_pattern)]
		set:                     {
			owned_fixture('API_KEY'):              owned_fixture('override')
			owned_fixture('KEEP_SET'):             owned_fixture('configured')
			owned_fixture('drop_custom'):          owned_fixture('readded')
			owned_fixture('Node_Repl_Auth_Token'): owned_fixture('restricted')
		}
		include_only:            [
			config_types.EnvironmentVariablePattern.new_case_insensitive(&keep_pattern),
			config_types.EnvironmentVariablePattern.new_case_insensitive(&key_pattern),
			config_types.EnvironmentVariablePattern.new_case_insensitive(&readded_pattern),
			config_types.EnvironmentVariablePattern.new_case_insensitive(&restricted_pattern),
		]
		use_profile:             true
	}
	pairs := [
		std_env.Var{ name: 'KEEP', value: 'inherited' },
		std_env.Var{ name: 'API_KEY', value: 'secret' },
		std_env.Var{ name: 'API_SECRET', value: 'removed' },
		std_env.Var{ name: 'DROP_CUSTOM', value: 'removed' },
		std_env.Var{ name: 'UNMATCHED', value: 'removed' },
	]
	expected := {
		'KEEP':            'inherited'
		'API_KEY':         'override'
		'KEEP_SET':        'configured'
		'drop_custom':     'readded'
		'CODEX_THREAD_ID': 'thread-owner'
	}
	borrowed_thread := BorrowedThreadId{ present: true, value: &thread_id }
	for _ in 0 .. 2 {
		result := populate_env(std_iter.owned_array(make_vars(&pairs)), &policy, borrowed_thread)
		assert result == expected
	}
	assert thread_id == 'thread-owner'
	assert exclude_pattern == 'DROP_*'
	assert policy.set['KEEP_SET'] == 'configured'
	assert policy.use_profile
}

// Derived Clone/PartialEq must retain independent pattern and map storage.
fn test_policy_clone_owns_patterns_keys_and_values() {
	pattern := owned_fixture('DROP_*')
	include_pattern := owned_fixture('KEEP?')
	policy := config_types.ShellEnvironmentPolicy{
		inherit:                 .core
		ignore_default_excludes: false
		exclude:                 [config_types.EnvironmentVariablePattern.new_case_insensitive(&pattern)]
		set:                     {
			owned_fixture('KEEP1'): owned_fixture('original')
		}
		include_only:            [config_types.EnvironmentVariablePattern.new(&include_pattern)]
		use_profile:             true
	}
	for _ in 0 .. 2 {
		mut cloned := policy.clone()
		assert cloned == policy
		cloned.set[owned_fixture('KEEP1')] = owned_fixture('changed')
		cloned.exclude.clear()
		cloned.include_only.clear()
		assert !(cloned == policy)
		assert policy.set['KEEP1'] == 'original'
		assert policy.exclude.len == 1
		assert policy.include_only.len == 1
	}
	assert pattern == 'DROP_*'
	assert include_pattern == 'KEEP?'
}

// The real-environment entry point preserves inherit-none: inherited variables
// are discarded, and its return still owns the cloned override and thread ID.
fn test_create_env_none_reuses_borrowed_policy_and_thread() {
	thread_id := owned_fixture('create-env-thread')
	policy := config_types.ShellEnvironmentPolicy{
		inherit: .none_
		set:     {
			owned_fixture('ONLY'): owned_fixture('configured')
		}
	}
	borrowed_thread := BorrowedThreadId{ present: true, value: &thread_id }
	mut expected := {
		'ONLY':            'configured'
		'CODEX_THREAD_ID': 'create-env-thread'
	}
	$if windows {
		expected['PATHEXT'] = '.COM;.EXE;.BAT;.CMD'
	}
	for _ in 0 .. 2 {
		assert create_env(&policy, borrowed_thread) == expected
	}
	assert policy.set['ONLY'] == 'configured'
	assert thread_id == 'create-env-thread'
}
