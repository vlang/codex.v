module shell_environment

import codex_protocol.config_types
import std_env
import std_ffi
import std_iter
import std_process

// Translated from protocol/src/shell_environment.rs at Codex
// 8e694e955ae02ca737230a5468c55d5847074072.
pub const codex_session_id_env_var = 'CODEX_SESSION_ID'
pub const codex_thread_id_env_var = 'CODEX_THREAD_ID'
pub const codex_exec_server_noise_auth_token_env_var = 'CODEX_EXEC_SERVER_NOISE_AUTH_TOKEN'
pub const openai_federation_rule_id_env_var = 'OPENAI_FEDERATION_RULE_ID'
pub const openai_identity_token_file_env_var = 'OPENAI_IDENTITY_TOKEN_FILE'
pub const openai_workload_identity_context_env_var = 'OPENAI_WORKLOAD_IDENTITY_CONTEXT'

// Environment variables that model-reachable child processes must not inherit.
pub const non_inheritable_env_vars = [
	codex_exec_server_noise_auth_token_env_var,
	'NODE_REPL_AUTH_TOKEN',
	openai_federation_rule_id_env_var,
	openai_identity_token_file_env_var,
	openai_workload_identity_context_env_var,
]

pub fn is_non_inheritable_env_var(name &string) bool {
	for index in 0 .. non_inheritable_env_vars.len {
		if ascii_eq_ignore_case(&non_inheritable_env_vars[index], name) { return true }
	}
	return false
}

// Configures a child command to omit non-inheritable variables from the
// process environment and explicit command overrides.
//
// This prevents accidental propagation of Codex launch context; it is not a
// filesystem security boundary for the referenced identity-token file.
pub fn scrub_non_inheritable_env_vars(mut command std_process.Command) {
	// The source collects owned OsString names before mutating Command. A
	// separate borrowed helper also ends V's iterator borrow before env_remove.
	configured_names := configured_command_env_names(&command)
	for index in 0 .. non_inheritable_env_vars.len {
		command.env_remove(&non_inheritable_env_vars[index])
	}
	mut inherited := std_env.vars_os()
	for {
		entry := inherited.next() or { break }
		name := entry.name
		view := name.to_str()
		if view.present && is_non_inheritable_env_var(view.value) {
			command.env_remove_os(&name)
		}
	}
	mut configured := std_iter.owned_array(configured_names).into_iter()
	for {
		name := configured.next() or { break }
		view := name.to_str()
		if view.present && is_non_inheritable_env_var(view.value) {
			command.env_remove_os(&name)
		}
	}
}

fn configured_command_env_names(command &std_process.Command) []std_ffi.OsString {
	mut names := []std_ffi.OsString{}
	mut configured := command.get_envs()
	for {
		entry := configured.next() or { break }
		names << entry.name.clone()
	}
	return names
}

// Copy view of Rust Option<&str>. When present, the string owner must remain
// alive for the call. This avoids consuming an owned V ?string merely to borrow
// it; the source to_string boundary in populate_env creates the returned owner.
pub struct BorrowedThreadId {
pub:
	present bool
	value   &string = unsafe { nil }
}

// Construct a shell environment from the supplied process environment and
// shell-environment policy.
pub fn create_env(policy &config_types.ShellEnvironmentPolicy, thread_id BorrowedThreadId) map[string]string {
	return create_env_from_vars(std_env.vars(), policy, thread_id)
}

pub fn create_env_from_vars[I](vars I, policy &config_types.ShellEnvironmentPolicy, thread_id BorrowedThreadId) map[string]string {
	mut env_map := populate_env(vars, policy, thread_id)
	$if windows {
		// This is a workaround to address the failures we are seeing in the
		// following tests when run via Bazel on Windows:
		//
		// ```
		// suite::shell_command::unicode_output::with_login
		// suite::shell_command::unicode_output::without_login
		// ```
		//
		// Currently, we can only reproduce these failures in CI, which makes
		// iteration times long, so we include this quick fix for now to unblock
		// getting the Windows Bazel build running.
		pathext := 'PATHEXT'
		mut found := false
		for key in env_map.keys() {
			if ascii_eq_ignore_case(&key, &pathext) {
				found = true
				break
			}
		}
		if !found { env_map[pathext.clone()] = '.COM;.EXE;.BAT;.CMD'.clone() }
	}
	return env_map
}

pub fn populate_env[I](vars I, policy &config_types.ShellEnvironmentPolicy, thread_id BorrowedThreadId) map[string]string {
	// Step 1 - determine the starting set of variables based on the
	// `inherit` strategy. The consumed iterator is obtained only in the All
	// and Core branches; None drops its input without visiting environment data.
	mut env_map := map[string]string{}
	match policy.inherit {
		.all {
			mut iter := vars.into_iter()
			for {
				entry := iter.next() or { break }
				env_map[entry.name] = entry.value
			}
		}
		.none_ {}
		.core {
			mut iter := vars.into_iter()
			for {
				entry := iter.next() or { break }
				mut allowed := false
				$if windows {
					for index in 0 .. windows_core_env_vars.len {
						if ascii_eq_ignore_case(&windows_core_env_vars[index], &entry.name) {
							allowed = true
							break
						}
					}
				} $else {
					for index in 0 .. unix_core_env_vars.len {
						if ascii_eq_ignore_case(&unix_core_env_vars[index], &entry.name) {
							allowed = true
							break
						}
					}
				}
				if allowed { env_map[entry.name] = entry.value }
			}
		}
	}
	// V maps lack Rust's retain callback. A temporary key list provides the
	// same deletion decisions without rebuilding or cloning retained values.
	// Step 2 - Apply the default exclude if not disabled.
	if !policy.ignore_default_excludes {
		key_pattern := '*KEY*'
		secret_pattern := '*SECRET*'
		token_pattern := '*TOKEN*'
		default_excludes := [
			config_types.EnvironmentVariablePattern.new_case_insensitive(&key_pattern),
			config_types.EnvironmentVariablePattern.new_case_insensitive(&secret_pattern),
			config_types.EnvironmentVariablePattern.new_case_insensitive(&token_pattern),
		]
		for key in env_map.keys() {
			if matches_any(&key, &default_excludes) { env_map.delete(key) }
		}
	}
	// Step 3 - Apply custom excludes.
	if policy.exclude.len != 0 {
		for key in env_map.keys() {
			if matches_any(&key, &policy.exclude) { env_map.delete(key) }
		}
	}
	// Step 4 - Apply user-provided overrides.
	for key, value in policy.set {
		$if windows {
			for existing in env_map.keys() {
				if ascii_eq_ignore_case(&existing, &key) { env_map.delete(existing) }
			}
		}
		env_map[key.clone()] = value.clone()
	}
	// Step 5 - If include_only is non-empty, keep only the matching vars.
	if policy.include_only.len != 0 {
		for key in env_map.keys() {
			if !matches_any(&key, &policy.include_only) { env_map.delete(key) }
		}
	}
	// Step 6 - Populate the thread ID environment variable when provided.
	if thread_id.present {
		env_map[codex_thread_id_env_var.clone()] = thread_id.value.clone()
	}
	// Restricted launch context cannot be restored through user-provided shell
	// environment overrides.
	for name in env_map.keys() {
		if is_non_inheritable_env_var(&name) { env_map.delete(name) }
	}
	return env_map
}

fn matches_any(name &string, patterns &[]config_types.EnvironmentVariablePattern) bool {
	for index in 0 .. patterns.len {
		if patterns[index].matches(name) { return true }
	}
	return false
}

$if !windows {
	const unix_core_env_vars = ['PATH', 'SHELL', 'TMPDIR', 'TEMP', 'TMP', 'HOME', 'LANG', 'LC_ALL',
		'LC_CTYPE', 'LOGNAME', 'USER']
}

$if windows {
	pub const windows_core_env_vars = [
		// Core path resolution
		'PATH',
		'PATHEXT',
		// Shell and system roots
		'SHELL',
		'COMSPEC',
		'SYSTEMROOT',
		'WINDIR',
		'SYSTEMDRIVE',
		// User context and profiles
		'USERNAME',
		'USERDOMAIN',
		'USERPROFILE',
		'HOMEDRIVE',
		'HOMEPATH',
		// Program locations
		'PROGRAMFILES',
		'PROGRAMFILES(X86)',
		'PROGRAMW6432',
		'PROGRAMDATA',
		// App data and caches
		'LOCALAPPDATA',
		'APPDATA',
		// Temp locations
		'TEMP',
		'TMP',
		'TMPDIR',
		// Common shells/pwsh hints
		'POWERSHELL',
		'PWSH',
	]
}
