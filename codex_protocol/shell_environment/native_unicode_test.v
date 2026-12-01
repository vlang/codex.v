module shell_environment

import codex_protocol.config_types
import std_env
import std_ffi
import std_process

const unicode_child_mode = 'CODEX_SHELL_ENVIRONMENT_UNICODE_MODE'

// Regression for the source's lazy std::env::vars iterator and Inherit::None
// branch. Each child inherits real native non-Unicode bytes (Unix) or a lone
// UTF-16 surrogate (Windows); no fabricated iterator stands in for OS state.
// This is a sole-test entry so V's compile-time test selection survives re-exec.
fn test_non_unicode_environment_is_validated_only_when_iteration_reaches_it() {
	if mode := std_env.var_os(&unicode_child_mode) {
		if mode.bytes == 'none' {
			policy := config_types.ShellEnvironmentPolicy{
				inherit: .none_
				set:     {
					'SAFE': 'value'
				}
			}
			environment := create_env(&policy, BorrowedThreadId{})
			assert environment['SAFE'] == 'value'
			$if windows {
				assert environment.len == 2
				assert environment['PATHEXT'] == '.COM;.EXE;.BAT;.CMD'
			} $else {
				assert environment.len == 1
			}
			println('inherit-none-observed')
			return
		}
		mut snapshot := std_env.vars()
		println('snapshot-created')
		for {
			snapshot.next() or { break }
		}
		assert false, 'Vars::next must reject non-Unicode native data'
		return
	}
	executable := std_env.current_exe() or { panic(err) }
	for mode in ['none', 'key', 'value'] {
		mut command := std_process.Command.new(&executable)
		command.env(&unicode_child_mode, &mode)
		mut key_bytes := owned_fixture('CODEX_NATIVE_UNICODE_')
		mut value_bytes := owned_fixture('value_')
		invalid := if os_uses_wide_environment() { '\xed\xa0\x80' } else { '\xff' }
		if mode == 'none' || mode == 'key' { key_bytes += invalid }
		if mode == 'none' || mode == 'value' { value_bytes += invalid }
		key := std_ffi.OsString.from(key_bytes)
		value := std_ffi.OsString.from(value_bytes)
		command.env_os(&key, &value)
		output := command.output() or { panic(err) }
		if mode == 'none' {
			assert output.status.success(), output.stderr
			assert output.stdout.contains('inherit-none-observed')
		} else {
			assert !output.status.success()
			assert output.stdout.contains('snapshot-created')
			expected := if mode == 'key' { key.debug() } else { value.debug() }
			assert output.stderr.contains('called `Result::unwrap()` on an `Err` value: ${expected}'), output.stderr
		}
	}
}

fn os_uses_wide_environment() bool {
	$if windows {
		return true
	} $else {
		return false
	}
}
