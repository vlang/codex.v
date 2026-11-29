module codex_utils_cli

fn test_returns_dash_when_empty() {
	empty_vars := []string{}
	assert format_env_display(BorrowedEnvDisplayMap{}, &empty_vars) == '-'
	empty_map := map[string]string{}
	assert format_env_display(BorrowedEnvDisplayMap{true, &empty_map}, &empty_vars) == '-'
}

fn test_formats_sorted_env_pairs() {
	mut env := map[string]string{}
	env['B'] = 'two'
	env['A'] = 'one'
	empty_vars := []string{}
	assert format_env_display(BorrowedEnvDisplayMap{true, &env}, &empty_vars) == 'A=*****, B=*****'
}

fn test_formats_env_vars_with_dollar_prefix() {
	vars := ['TOKEN', 'PATH']
	assert format_env_display(BorrowedEnvDisplayMap{}, &vars) == 'TOKEN=*****, PATH=*****'
}

fn test_combines_env_pairs_and_vars() {
	mut env := map[string]string{}
	env['HOME'] = '/tmp'
	vars := ['TOKEN']
	assert format_env_display(BorrowedEnvDisplayMap{true, &env}, &vars) == 'HOME=*****, TOKEN=*****'
}
