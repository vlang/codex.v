module account

import codex_protocol.auth

struct RecordedDebug {
mut:
	fields []string
	fail   bool
}

fn (mut formatter RecordedDebug) write_str(value &string) ! {
	if formatter.fail { return error('formatter failed') }
	formatter.fields << value.clone()
}

fn (mut formatter RecordedDebug) debug_struct_field1_finish(type_name &string, field_name &string, value &bool) ! {
	if formatter.fail { return error('formatter failed') }
	formatter.fields << type_name.clone()
	formatter.fields << field_name.clone()
	formatter.fields << (*value).str()
}

fn (mut formatter RecordedDebug) debug_struct_field2_finish(type_name &string, first_name &string, first &BorrowedProviderEmail, second_name &string, second &PlanType) ! {
	if formatter.fail { return error('formatter failed') }
	formatter.fields << type_name.clone()
	formatter.fields << first_name.clone()
	if email := first.owner.email {
		formatter.fields << 'Some:${email}'
	} else {
		formatter.fields << 'None'
	}
	formatter.fields << second_name.clone()
	formatter.fields << second.debug_name()
}

fn owned(text string) string {
	$if ownership ? {
		return text.to_owned()
	}
	return text.clone()
}

fn test_provider_account_clone_equality_and_debug_retain_heap_email() ! {
	email := owned('person@example.test')
	provider := ProviderAccount(ChatgptAccount{ email: email, plan_type: .edu_pro })
	for _ in 0 .. 3 {
		cloned := provider.clone()
		assert provider == cloned
		mut formatter := RecordedDebug{}
		provider.debug_fmt(mut formatter)!
		assert formatter.fields == ['Chatgpt', 'email', 'Some:person@example.test', 'plan_type',
			'EduPro']
	}
	assert provider != ProviderAccount(ChatgptAccount{ plan_type: .edu_pro })
	assert provider != ProviderAccount(ChatgptAccount{ email: owned('person@example.test'), plan_type: .free })
	assert provider != ProviderAccount(ChatgptAccount{ email: owned('different@example.test'), plan_type: .edu_pro })
	mut failed := RecordedDebug{ fail: true }
	if _ := provider.debug_fmt(mut failed) {
		assert false
	} else {
		assert err.msg() == 'formatter failed'
	}
	assert provider == ProviderAccount(ChatgptAccount{ email: owned('person@example.test'), plan_type: .edu_pro })
}

fn test_provider_account_debug_and_clone_preserve_each_variant() ! {
	providers := [
		ProviderAccount(ApiKeyAccount{}),
		ProviderAccount(ChatgptAccount{ plan_type: .team }),
		ProviderAccount(AmazonBedrockAccount{ uses_codex_managed_credentials: true }),
		ProviderAccount(AmazonBedrockAccount{ uses_codex_managed_credentials: false }),
	]
	expected := [
		['ApiKey'],
		['Chatgpt', 'email', 'None', 'plan_type', 'Team'],
		['AmazonBedrock', 'uses_codex_managed_credentials', 'true'],
		['AmazonBedrock', 'uses_codex_managed_credentials', 'false'],
	]
	for index in 0 .. providers.len {
		provider := &providers[index]
		assert *provider == provider.clone()
		mut formatter := RecordedDebug{}
		provider.debug_fmt(mut formatter)!
		assert formatter.fields == expected[index]
		for other in index + 1 .. providers.len {
			assert *provider != providers[other]
		}
	}
}

fn test_account_plan_borrows_heap_owned_json_and_preserves_debug_errors() ! {
	wire := owned('"self_serve_business_prolite"')
	object := owned('{"future-tier":null}')
	for _ in 0 .. 3 {
		plan := PlanType.deserialize_json(&wire)!
		assert plan.serialize_json()! == wire
		assert PlanType.deserialize_json(&object)! == .unknown
		mut formatter := RecordedDebug{}
		plan.debug_fmt(mut formatter)!
		assert formatter.fields == ['SelfServeBusinessProLite']
	}
	assert wire == '"self_serve_business_prolite"'
	assert object == '{"future-tier":null}'
	unknown := auth.PlanType(auth.UnknownPlan{ value: owned('future-tier') })
	assert PlanType.from_auth_plan_type(unknown) == .unknown
	mut failed := RecordedDebug{ fail: true }
	if _ := PlanType.unknown.debug_fmt(mut failed) {
		assert false
	} else {
		assert err.msg() == 'formatter failed'
	}
}
