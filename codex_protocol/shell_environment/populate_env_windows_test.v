module shell_environment

import codex_protocol.config_types
import std_env
import std_iter

// protocol/src/shell_environment.rs::windows_tests. The platform filename
// retains Rust's Windows-only test selection instead of passing an empty test.
fn test_core_inherit_preserves_windows_startup_vars_case_insensitively() {
	pairs := [
		std_env.Var{ name: 'Shell', value: 'C:\\Program Files\\Git\\bin\\bash.exe' },
		std_env.Var{ name: 'SystemRoot', value: 'C:\\Windows' },
		std_env.Var{ name: 'WinDir', value: 'C:\\Windows' },
		std_env.Var{ name: 'AppData', value: 'C:\\Users\\codex\\AppData\\Roaming' },
		std_env.Var{ name: 'TmpDir', value: 'C:\\Temp\\custom' },
		std_env.Var{ name: 'OPENAI_API_KEY', value: 'secret' },
	]
	vars := make_vars(&pairs)
	policy := config_types.ShellEnvironmentPolicy{
		inherit:                 .core
		ignore_default_excludes: true
	}
	// Check a few sample vars instead of the full Windows core list.
	result := populate_env(std_iter.owned_array(vars), &policy, BorrowedThreadId{})
	expected := {
		'Shell':      'C:\\Program Files\\Git\\bin\\bash.exe'
		'SystemRoot': 'C:\\Windows'
		'WinDir':     'C:\\Windows'
		'AppData':    'C:\\Users\\codex\\AppData\\Roaming'
		'TmpDir':     'C:\\Temp\\custom'
	}
	assert result == expected
	policy_with_override := config_types.ShellEnvironmentPolicy{
		inherit:                 .all
		ignore_default_excludes: true
		set:                     {
			'gh_host': 'github.trusted.example'
		}
	}
	stale_pairs := [std_env.Var{ name: 'GH_HOST', value: 'github.stale.example' }]
	assert populate_env(std_iter.owned_array(make_vars(&stale_pairs)), &policy_with_override,
		BorrowedThreadId{}) == {
		'gh_host': 'github.trusted.example'
	}
}

fn test_create_env_inserts_pathext_on_windows_when_missing() {
	policy := config_types.ShellEnvironmentPolicy{
		inherit:                 .none_
		ignore_default_excludes: true
	}
	result := create_env_from_vars(std_iter.owned_array([]std_env.Var{}), &policy,
		BorrowedThreadId{})
	expected := {
		'PATHEXT': '.COM;.EXE;.BAT;.CMD'
	}
	assert result == expected
}
