module shell_environment

import std_env
import std_path
import std_process

const child_mode_env_var = 'CODEX_SHELL_ENVIRONMENT_SCRUBBER_TEST_MODE'
const test_name = 'test_command_scrubber_removes_names_from_real_child_environment'

// protocol/src/shell_environment_tests.rs. This entry intentionally contains
// exactly one test: V selects tests while compiling, whereas Rust's test binary
// interprets --exact at runtime. Re-executing this V entry therefore runs the
// same selected test, with the original inherited/explicit environment setup.
fn test_command_scrubber_removes_names_from_real_child_environment() {
	if std_env.var_os(&child_mode_env_var) == none {
		executable := std_env.current_exe() or { panic('locate current test binary: ${err}') }
		mut command := std_process.Command.new(&executable)
		command.args([test_name.clone(), '--exact'.clone(), '--nocapture'.clone()])
		child_mode := '1'
		inherited_name := 'Node_Repl_Auth_Token'
		inherited_token := 'inherited-token'
		federation_name := 'OpenAI_Federation_Rule_Id'
		inherited_rule := 'inherited-rule'
		workload_name := 'OpenAI_Workload_Identity_Context'
		workload := '{"instance_id":"box-one"}'
		noise_name := 'Codex_Exec_Server_Noise_Auth_Token'
		noise_token := 'inherited-noise-token'
		command.env(&child_mode_env_var, &child_mode)
		command.env(&inherited_name, &inherited_token)
		command.env(&federation_name, &inherited_rule)
		command.env(&workload_name, &workload)
		command.env(&noise_name, &noise_token)
		output := command.output() or { panic('run inherited-environment test process: ${err}') }
		stdout := decode_test_output_lossy(&output.stdout)
		stderr := decode_test_output_lossy(&output.stderr)
		assert output.status.success(), 'child failed\nstdout:\n${*stdout.as_str()}\nstderr:\n${*stderr.as_str()}'
		return
	}
	mut command := environment_command()
	node_name := 'NODE_REPL_AUTH_TOKEN'
	configured_token := 'configured-token'
	identity_name := 'openai_identity_token_file'
	identity_file := '/run/identity-token'
	configured_noise_token := 'configured-noise-token'
	safe_name := 'SAFE'
	safe_value := 'value'
	command.env(&node_name, &configured_token)
	command.env(&identity_name, &identity_file)
	command.env(&codex_exec_server_noise_auth_token_env_var, &configured_noise_token)
	command.env(&safe_name, &safe_value)
	scrub_non_inheritable_env_vars(mut command)
	output := command.output() or { panic('read child environment: ${err}') }
	assert output.status.success()
	stdout := decode_test_output_lossy(&output.stdout)
	mut lines := TestLines{ source: stdout.as_str() }
	mut restricted_names := []string{}
	for {
		line := lines.next() or { break }
		if separator := line.index('=') {
			name := line[..separator]
			if is_non_inheritable_env_var(&name) { restricted_names << name }
		}
	}
	assert restricted_names == []string{}
}

fn environment_command() std_process.Command {
	$if windows {
		mut command := std_process.Command.new_owned(std_path.PathBuf.from('cmd.exe'))
		command.args(['/D'.clone(), '/C'.clone(), 'set'.clone()])
		return command
	} $else {
		return std_process.Command.new_owned(std_path.PathBuf.from('env'))
	}
}
