module main

import os

fn test_help_aliases_describe_the_partial_port() {
	for option in ['--help', '-h'] {
		args := [option]
		message, status := cli_response(&args)
		assert status == 0
		assert message.contains('Usage: codex.v [--help | --version]')
		assert message.contains('interactive Codex runtime has not been translated yet')
	}
}

fn test_version_aliases_identify_the_v_port() {
	for option in ['--version', '-V'] {
		args := [option]
		message, status := cli_response(&args)
		assert status == 0
		assert message == 'codex.v 0.0.1 (V port)'
	}
}

fn test_untranslated_runtime_requests_fail() {
	for args in [
		[]string{},
		['write a program'],
		['exec', 'write a program'],
		['--unknown'],
		['--help', 'write a program'],
	] {
		message, status := cli_response(&args)
		assert status != 0
		assert message.contains('interactive Codex runtime has not been translated yet')
		assert message.contains('--help')
	}
}

fn test_dispatch_borrows_reusable_arguments() {
	mut args := []string{}
	$if ownership ? {
		args << '--help'.to_owned()
	} $else {
		args << '--help'
	}
	first, first_status := cli_response(&args)
	second, second_status := cli_response(&args)
	assert first_status == 0
	assert second_status == 0
	assert first == second
	assert args == ['--help']
}

fn test_root_build_imports_every_translated_module() {
	root := @VMODROOT
	manifest := os.read_file(os.join_path(root, 'cmd', 'codex', 'modules.v')) or { panic(err) }
	mut imported := map[string]bool{}
	for line in manifest.split_into_lines() {
		trimmed := line.trim_space()
		if trimmed.starts_with('import ') {
			imported[trimmed.all_after('import ').all_before(' ')] = true
		}
	}
	mut expected := map[string]bool{}
	for path in os.walk_ext(root, '.v') {
		if path.ends_with('_test.v') {
			continue
		}
		directory := os.dir(path[root.len + 1..])
		// The root may contain the default binary named codex.v. The CLI is the
		// entry module, so neither directory belongs in its own import inventory.
		if directory == '.' || directory == os.join_path('cmd', 'codex') {
			continue
		}
		expected[directory.replace(os.path_separator, '.')] = true
	}
	mut missing := []string{}
	for name, _ in expected {
		if name !in imported {
			missing << name
		}
	}
	missing.sort()
	assert missing.len == 0, 'Missing translated modules in cmd/codex/modules.v: ${missing}'
}
