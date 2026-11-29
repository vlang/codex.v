module codex_utils_cli

import codex_protocol.thread_id
import codex_shell_command.parse_command

fn cli_owned_fixture(value string) string {
	$if ownership ? {
		return value.to_owned()
	} $else {
		return value.clone()
	}
}

struct EnvName {
	value string
}

fn (name &EnvName) as_ref() &string {
	return &name.value
}

fn test_env_display_borrows_maps_and_generic_names() {
	values := {
		cli_owned_fixture('SECRET'): cli_owned_fixture('secret-value')
	}
	variables := [cli_owned_fixture('TOKEN'), cli_owned_fixture('TOKEN')]
	view := BorrowedEnvDisplayMap{true, &values}
	assert format_env_display(view, &variables) == 'SECRET=*****, TOKEN=*****, TOKEN=*****'
	assert format_env_display(view, &variables) == 'SECRET=*****, TOKEN=*****, TOKEN=*****'
	assert values['SECRET'] == 'secret-value'
	assert variables == ['TOKEN', 'TOKEN']
	wrapped_names := [EnvName{cli_owned_fixture('TOKEN')}]
	assert format_env_display(view, &wrapped_names) == 'SECRET=*****, TOKEN=*****'
	assert format_env_display(view, &wrapped_names) == 'SECRET=*****, TOKEN=*****'
	assert wrapped_names[0].value == 'TOKEN'
}

fn test_resume_borrows_names_and_preserves_empty_and_nul_paths() ! {
	name := cli_owned_fixture('two words')
	view := BorrowedThreadName{true, &name}
	assert resume_command(view, BorrowedResumeThreadId{})? == "codex resume 'two words'"
	assert resume_command(view, BorrowedResumeThreadId{})? == "codex resume 'two words'"
	assert name == 'two words'
	id_source := cli_owned_fixture('123e4567-e89b-12d3-a456-426614174000')
	id := thread_id.from_string(&id_source)!
	id_view := BorrowedResumeThreadId{true, &id}
	empty := cli_owned_fixture('')
	empty_view := BorrowedThreadName{true, &empty}
	assert resume_command(empty_view, id_view)? == 'codex resume 123e4567-e89b-12d3-a456-426614174000'
	assert resume_hint(empty_view, id_view)? == 'codex resume 123e4567-e89b-12d3-a456-426614174000'
	assert resume_command(view, id_view)? == "codex resume 'two words'"
	assert resume_hint(view, id_view)? == 'codex resume, then select two words (123e4567-e89b-12d3-a456-426614174000)'
	assert id.str() == '123e4567-e89b-12d3-a456-426614174000'
	assert empty == ''
	assert id_source == '123e4567-e89b-12d3-a456-426614174000'
	nul := cli_owned_fixture('name\0with-nul')
	assert resume_command(BorrowedThreadName{true, &nul}, BorrowedResumeThreadId{})? == 'codex resume <command included NUL byte>'
	assert nul == 'name\0with-nul'
	tokens := [cli_owned_fixture('before'), cli_owned_fixture('nul\0byte')]
	assert parse_command.shlex_join(&tokens) == '<command included NUL byte>'
	assert parse_command.shlex_join(&tokens) == '<command included NUL byte>'
	assert tokens == ['before', 'nul\0byte']
}
