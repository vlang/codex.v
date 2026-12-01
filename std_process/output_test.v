module std_process

import std_env
import std_ffi
import std_io
import std_path

// Original output tests from Rust 1.95 library/std/src/process/tests.rs.
fn test_process_output_fail_to_start() {
	path := std_path.PathBuf.from('/no-binary-by-this-name-should-exist')
	mut command := Command.new(&path)
	command.output() or {
		assert err is std_io.Error
		if err is std_io.Error {
			assert err.kind() == .not_found
		}
		return
	}
	assert false, 'missing executable succeeded'
}

fn test_process_output_output() {
	mut command := output_test_shell()
	$if windows {
		command.args(['/C', 'echo hello'])
	} $else {
		command.args(['-c', 'echo hello'])
	}
	output := command.output() or { panic(err) }
	assert output.status.success()
	assert output.stdout.trim_space() == 'hello'
	assert output.stderr == ''
}

fn test_process_output_error() {
	mut command := if os_is_windows() {
		output_test_shell()
	} else {
		Command.new_owned(std_path.PathBuf.from('mkdir'))
	}
	$if windows {
		command.args(['/C', 'mkdir .'])
	} $else {
		command.args(['./'])
	}
	output := command.output() or { panic(err) }
	assert output.status.code() != none
	assert output.status.code() != ?i32(0)
	assert output.stdout == ''
	assert output.stderr.len != 0
}

fn os_is_windows() bool {
	$if windows {
		return true
	} $else {
		return false
	}
}

fn output_test_shell() Command {
	$if windows {
		return Command.new_owned(std_path.PathBuf.from('cmd'))
	} $else {
		return Command.new_owned(std_path.PathBuf.from('/bin/sh'))
	}
}

fn output_test_env() Command {
	$if windows {
		mut command := Command.new_owned(std_path.PathBuf.from('cmd'))
		command.args(['/c', 'set'])
		return command
	} $else {
		return Command.new_owned(std_path.PathBuf.from('env'))
	}
}

fn test_override_env() {
	// In chrooted/Nix builds, env may only exist in the explicitly supplied
	// PATH, rather than a default /bin or /usr/bin. Preserve the source setup.
	mut command := output_test_env()
	command.env_clear()
	name := 'RUN_TEST_NEW_ENV'
	value := '123'
	command.env(&name, &value)
	path := 'PATH'
	if inherited := std_env.var_os(&path) {
		native_name := std_ffi.OsString.from('PATH')
		command.env_os(&native_name, &inherited)
	}
	output := command.output() or { panic(err) }
	assert output.stdout.contains('RUN_TEST_NEW_ENV=123'), "didn't find RUN_TEST_NEW_ENV inside of:\n\n${output.stdout}"
}

fn test_add_to_env() {
	mut command := output_test_env()
	name := 'RUN_TEST_NEW_ENV'
	value := '123'
	command.env(&name, &value)
	output := command.output() or { panic(err) }
	assert output.stdout.contains('RUN_TEST_NEW_ENV=123'), "didn't find RUN_TEST_NEW_ENV inside of:\n\n${output.stdout}"
}

// Public Command::get_envs doc fixture plus CommandEnv::clear/remove branches.
fn test_get_envs_preserves_sorted_borrowed_overrides_and_removals() {
	mut command := Command.new_owned(std_path.PathBuf.from('ls'))
	mut name := 'TERM'
	mut value := 'dumb'
	$if ownership ? {
		name = name.to_owned()
		value = value.to_owned()
	}
	remove := 'TZ'
	command.env(&name, &value)
	command.env_remove(&remove)
	for _ in 0 .. 2 {
		mut iter := command.get_envs()
		assert iter.len() == 2
		lower, upper := iter.size_hint()
		assert lower == 2
		assert upper == ?int(2)
		term := iter.next() or { panic('missing TERM') }
		assert term.name.bytes == 'TERM'
		assert term.value.present
		assert term.value.value.bytes == 'dumb'
		tz := iter.next() or { panic('missing TZ') }
		assert tz.name.bytes == 'TZ'
		assert !tz.value.present
		assert iter.is_empty()
		assert iter.next() == none
	}
	assert name == 'TERM'
	assert value == 'dumb'
	command.env_clear()
	assert command.get_envs().is_empty()
	command.env(&name, &value)
	command.env_remove(&name)
	assert command.get_envs().is_empty()
}

// Integration of source read_output's two-pipe poll loop. Each pipe receives
// more than its kernel capacity, so sequential capture would deadlock here.
fn test_large_stdout_and_stderr_are_separate_and_piped_stdin_is_closed() {
	$if !windows {
		mut command := output_test_shell()
		command.args(['-c',
			'read ignored; i=0; while [ "$i" -lt 4096 ]; do printf "0123456789abcdef0123456789abcdef\\n"; printf "fedcba9876543210fedcba9876543210\\n" >&2; i=$((i + 1)); done'])
		command.stdin(.piped)
		output := command.output() or { panic(err) }
		assert output.status.success()
		assert output.stdout == '0123456789abcdef0123456789abcdef\n'.repeat(4096)
		assert output.stderr == 'fedcba9876543210fedcba9876543210\n'.repeat(4096)
	}
}

// Unix CString validation is sticky for program/args and for an environment
// that has already been captured. A removed uncaptured NUL name need not fail.
fn test_unix_nul_errors_are_typed_and_environment_removal_is_not_a_set() {
	$if !windows {
		mut command := output_test_env()
		bad_name := 'has-some-\x00\x00s-inside'
		value := 'value'
		command.env(&bad_name, &value)
		command.env_remove(&bad_name)
		_ := command.output() or { panic(err) }
		command.env(&bad_name, &value)
		mut failed := false
		command.output() or {
			assert err is std_io.Error
			if err is std_io.Error {
				assert err.kind() == .invalid_input
				assert err.msg() == 'nul byte found in provided data'
			}
			failed = true
			Output{}
		}
		assert failed
		command.env_remove(&bad_name)
		command.output() or {
			assert err is std_io.Error
			if err is std_io.Error {
				assert err.kind() == .invalid_input
			}
			return
		}
		assert false, 'capture must retain the source saw_nul flag'
	}
}
