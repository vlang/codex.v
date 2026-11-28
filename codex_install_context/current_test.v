module codex_install_context

fn test_live_current_context_initializes_and_reuses_shared_owner() {
	// This test executable has no fixture override: discovery must run against
	// the actual executable and process environment, then retain the same owner.
	first := InstallContext.current()
	second := InstallContext.current()
	assert voidptr(first) == voidptr(second)
	assert first.rg_command() == second.rg_command()
	assert first.code_mode_host_program() == second.code_mode_host_program()
	copy := first.clone()
	assert copy == *first
	assert voidptr(InstallContext.current()) == voidptr(first)
}
