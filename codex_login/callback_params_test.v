module codex_login

fn test_accepts_the_original_oauth_state() {
	state := 'expected-state'
	expected := 'expected-state'
	assert login_callback_result_from_state(&state, &expected)? == LoginCallbackResult{}
}

fn test_accepts_the_allowlisted_life_sciences_suffix() {
	state := 'expected-state.onboarding_entrypoint=life_sciences'
	expected := 'expected-state'
	assert login_callback_result_from_state(&state, &expected)? == LoginCallbackResult{ onboarding_entrypoint: .life_sciences }
}

fn test_rejects_a_suffix_when_the_nonce_does_not_match() {
	state := 'different-state.onboarding_entrypoint=life_sciences'
	expected := 'expected-state'
	assert login_callback_result_from_state(&state, &expected) == none
}

fn test_rejects_unrecognized_or_repeated_suffixes() {
	expected := 'expected-state'
	for callback_state in ['expected-state.onboarding_entrypoint=unknown',
		'expected-state.onboarding_entrypoint=life_sciences.onboarding_entrypoint=life_sciences',
		'expected-state.extra=value.onboarding_entrypoint=life_sciences'] {
		assert login_callback_result_from_state(&callback_state, &expected) == none, 'unexpectedly accepted ${callback_state}'
	}
}

fn test_callback_state_borrows_reusable_heap_strings() {
	mut state := 'expected-state.onboarding_entrypoint=life_sciences'
	mut expected := 'expected-state'
	$if ownership ? {
		state = state.to_owned()
		expected = expected.to_owned()
	}
	first := login_callback_result_from_state(&state, &expected)?
	second := login_callback_result_from_state(&state, &expected)?
	assert first == second
	assert state == 'expected-state.onboarding_entrypoint=life_sciences'
	assert expected == 'expected-state'
}
