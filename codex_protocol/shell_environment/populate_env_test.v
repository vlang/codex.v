module shell_environment

import codex_protocol.config_types
import std_env
import std_iter

// protocol/src/shell_environment_tests.rs, unchanged input and whole-map oracle.
fn test_non_inheritable_environment_is_removed_after_policy_overrides() {
	pairs := [
		std_env.Var{ name: 'SAFE', value: 'inherited' },
		std_env.Var{ name: 'node_repl_auth_token', value: 'inherited-token' },
		std_env.Var{ name: 'openai_federation_rule_id', value: 'inherited-rule' },
		std_env.Var{ name: 'OPENAI_WORKLOAD_IDENTITY_CONTEXT', value: '{"instance_id":"box-one"}' },
		std_env.Var{ name: 'codex_exec_server_noise_auth_token', value: 'inherited-noise-token' },
	]
	vars := make_vars(&pairs)
	policy := config_types.ShellEnvironmentPolicy{
		inherit:                 .all
		ignore_default_excludes: true
		set:                     {
			'SAFE':                               'override'
			'Node_Repl_Auth_Token':               'configured-token'
			'OpenAI_Identity_Token_File':         '/run/identity-token'
			'Codex_Exec_Server_Noise_Auth_Token': 'configured-noise-token'
		}
	}
	assert populate_env(std_iter.owned_array(vars), &policy, BorrowedThreadId{}) == {
		'SAFE': 'override'
	}
}

$if !windows {
	// protocol/src/shell_environment.rs::non_windows_tests.
	fn test_core_inherit_preserves_non_windows_core_vars_case_insensitively() {
		pairs := [
			std_env.Var{ name: 'path', value: '/usr/bin' },
			std_env.Var{ name: 'home', value: '/home/codex' },
			std_env.Var{ name: 'TmpDir', value: '/tmp/custom' },
			std_env.Var{ name: 'OPENAI_API_KEY', value: 'secret' },
		]
		vars := make_vars(&pairs)
		policy := config_types.ShellEnvironmentPolicy{
			inherit:                 .core
			ignore_default_excludes: true
		}
		result := populate_env(std_iter.owned_array(vars), &policy, BorrowedThreadId{})
		expected := {
			'path':   '/usr/bin'
			'home':   '/home/codex'
			'TmpDir': '/tmp/custom'
		}
		assert result == expected
	}
}
