module account

// Free is the source's #[default] variant and the first V enum value, preserving
// both explicit Default construction and defaults in containing structs.
pub fn PlanType.default() PlanType {
	return .free
}

// PlanType's Copy, Clone, PartialEq and Eq derives use its value representation.
pub fn (plan PlanType) clone() PlanType {
	return plan
}

// Rust derives Debug with the original variant spellings. The existing TUI
// status consumer uses this owned formatting boundary for its title-cased label.
pub fn (plan PlanType) debug_name() string {
	return match plan {
		.free { 'Free'.clone() }
		.go { 'Go'.clone() }
		.plus { 'Plus'.clone() }
		.pro { 'Pro'.clone() }
		.pro_lite { 'ProLite'.clone() }
		.team { 'Team'.clone() }
		.self_serve_business_pro_lite { 'SelfServeBusinessProLite'.clone() }
		.self_serve_business_usage_based { 'SelfServeBusinessUsageBased'.clone() }
		.business { 'Business'.clone() }
		.ent26 { 'Ent26'.clone() }
		.enterprise_cbp_automation { 'EnterpriseCbpAutomation'.clone() }
		.enterprise_cbp_usage_based { 'EnterpriseCbpUsageBased'.clone() }
		.enterprise { 'Enterprise'.clone() }
		.edu { 'Edu'.clone() }
		.edu_plus { 'EduPlus'.clone() }
		.edu_pro { 'EduPro'.clone() }
		.unknown { 'Unknown'.clone() }
	}
}

pub fn (plan PlanType) debug_fmt[F](mut formatter F) ! {
	name := plan.debug_name()
	formatter.write_str(&name)!
}

// The source's ProviderAccount Clone derive retains the variant and clones the
// optional email only at the source's owned Clone boundary. V supplies the same
// fieldwise PartialEq/Eq operation for these sum-type variants.
pub fn (provider &ProviderAccount) clone() ProviderAccount {
	match provider {
		ApiKeyAccount { return ApiKeyAccount{} }
		ChatgptAccount {
			mut email := ?string(none)
			if value := provider.email { email = value.clone() }
			return ChatgptAccount{ email: email, plan_type: provider.plan_type }
		}
		AmazonBedrockAccount {
			return AmazonBedrockAccount{
				uses_codex_managed_credentials: provider.uses_codex_managed_credentials
			}
		}
	}
}

// Owner-retaining view of the Debug derive's &Option<String>. V cannot reliably
// construct references to resource-bearing Option values.
pub struct BorrowedProviderEmail {
pub:
	owner &ChatgptAccount
}

// Rust's Debug derive delegates to the caller's formatter, including its field
// formatting and errors. No independent debug-string formatter is substituted.
pub fn (provider &ProviderAccount) debug_fmt[F](mut formatter F) ! {
	match provider {
		ApiKeyAccount {
			name := 'ApiKey'
			formatter.write_str(&name)!
		}
		ChatgptAccount {
			name := 'Chatgpt'
			email_name := 'email'
			plan_name := 'plan_type'
			email := BorrowedProviderEmail{ owner: provider }
			formatter.debug_struct_field2_finish(&name, &email_name, &email, &plan_name,
				&provider.plan_type)!
		}
		AmazonBedrockAccount {
			name := 'AmazonBedrock'
			field_name := 'uses_codex_managed_credentials'
			formatter.debug_struct_field1_finish(&name, &field_name,
				&provider.uses_codex_managed_credentials)!
		}
	}
}
