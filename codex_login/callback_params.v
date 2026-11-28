module codex_login

const life_sciences_oauth_state_suffix = '.onboarding_entrypoint=life_sciences'

pub enum LoginOnboardingEntrypoint {
	life_sciences
}

pub struct LoginCallbackResult {
pub mut:
	onboarding_entrypoint ?LoginOnboardingEntrypoint
}

pub fn login_callback_result_from_state(callback_state &string, expected_state &string) ?LoginCallbackResult {
	if *callback_state == *expected_state {
		return LoginCallbackResult{}
	}
	if callback_state.ends_with(life_sciences_oauth_state_suffix)
		&& (*callback_state)[..callback_state.len - life_sciences_oauth_state_suffix.len] == *expected_state {
		return LoginCallbackResult{ onboarding_entrypoint: .life_sciences }
	}
	return none
}
