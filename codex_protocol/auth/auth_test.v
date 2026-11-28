module auth

import serde_json

fn test_plan_type_deserializes_raw_aliases() ! {
	hc := '"hc"'
	education := '"education"'
	automation := '"enterprise_cbp_automation"'
	assert deserialize_plan_type(&hc)! == PlanType(KnownPlan.enterprise)
	assert deserialize_plan_type(&education)! == PlanType(KnownPlan.edu)
	assert deserialize_plan_type(&automation)! == PlanType(KnownPlan.enterprise_cbp_automation)
	for pair in [
		PlanCase{'edu_plus', .edu_plus},
		PlanCase{'edu_pro', .edu_pro},
	] {
		expected := PlanType(pair.known)
		assert PlanType.from_raw_value(&pair.raw) == expected
		wire := serde_json.quote_string(&pair.raw)
		assert deserialize_plan_type(&wire)! == expected
		assert pair.known.raw_value() == pair.raw
	}
}

struct PlanCase {
	raw   string
	known KnownPlan
}

fn test_plan_deserialization_retains_unknowns_and_distinguishes_raw_normalization() ! {
	upper := 'EDUCATION'
	assert PlanType.from_raw_value(&upper) == PlanType(KnownPlan.edu)
	wire := '"EDUCATION"'
	decoded := deserialize_plan_type(&wire)!
	assert decoded == PlanType(UnknownPlan{ value: 'EDUCATION' })
	assert decoded.serialize_json()! == wire
	for unknown in ['Future-Plan', '', ' enterprise', 'Édu'] {
		from_raw := PlanType.from_raw_value(&unknown)
		assert from_raw == PlanType(UnknownPlan{ value: unknown.clone() })
		json := serde_json.quote_string(&unknown)
		assert deserialize_plan_type(&json)! == from_raw
	}
	for invalid in ['null', '42', '{}', '[]', 'false'] {
		if _ := deserialize_plan_type(&invalid) {
			assert false, 'plan must be a JSON string'
		}
	}
}

fn test_known_plan_aliases_serialize_to_canonical_wire_names() ! {
	for pair in [PlanCase{'hc', .enterprise}, PlanCase{'education', .edu}] {
		wire := serde_json.quote_string(&pair.raw)
		plan := deserialize_plan_type(&wire)!
		canonical := pair.known.raw_value()
		assert plan.serialize_json()! == serde_json.quote_string(&canonical)
	}
	for known in [KnownPlan.free, .go, .plus, .pro, .pro_lite, .team, .self_serve_business_pro_lite,
		.self_serve_business_usage_based, .business, .ent26, .enterprise_cbp_automation,
		.enterprise_cbp_usage_based, .enterprise, .edu, .edu_plus, .edu_pro] {
		wire := known.serialize_json()!
		assert deserialize_known_plan(&wire)! == known
		raw := known.raw_value()
		assert PlanType.from_raw_value(&raw) == PlanType(known)
	}
}

fn test_auth_mode_wire_roundtrip_and_account_classification() ! {
	for mode in [AuthMode.api_key, .chatgpt, .chatgpt_auth_tokens, .headers, .agent_identity,
		.personal_access_token, .bedrock_api_key, .bedrock_access_keys] {
		wire := mode.serialize_json()!
		assert deserialize_auth_mode(&wire)! == mode
		assert mode.has_chatgpt_account() == (mode in [.chatgpt, .chatgpt_auth_tokens,
			.personal_access_token])
		assert mode.uses_codex_backend() == (mode !in [.api_key, .bedrock_api_key,
			.bedrock_access_keys])
	}
	invalid := '"chatgpt_auth_tokens"'
	if _ := deserialize_auth_mode(&invalid) {
		assert false, 'Rust wire names must be preserved'
	}
}

fn test_serde_unit_enums_accept_only_single_entry_null_maps() ! {
	for mode in [AuthMode.api_key, .chatgpt, .chatgpt_auth_tokens, .headers, .agent_identity,
		.personal_access_token, .bedrock_api_key, .bedrock_access_keys] {
		wire := mode.serialize_json()!
		object := '{${wire}:null}'
		assert deserialize_auth_mode(&object)! == mode
	}
	for pair in [PlanCase{'hc', .enterprise}, PlanCase{'education', .edu},
		PlanCase{'prolite', .pro_lite}, PlanCase{'free', .free}] {
		object := '{"${pair.raw}":null}'
		assert deserialize_known_plan(&object)! == pair.known
		plan := deserialize_plan_type(&object)!
		assert plan == PlanType(pair.known)
		assert plan.serialize_json()! == pair.known.serialize_json()!
	}
	for invalid in ['{}', '{"free":null,"free":null}', '{"free":null,"pro":null}', '{"future":null}',
		'{"FREE":null}', '{"free":{}}', '{"free":[]}', '{"free":false}', '{"free":0}', '{"free":""}',
		'["free"]'] {
		if _ := deserialize_known_plan(&invalid) {
			assert false, 'invalid known plan accepted: ${invalid}'
		}
		if _ := deserialize_plan_type(&invalid) {
			assert false, 'invalid plan accepted: ${invalid}'
		}
	}
	for invalid in ['{}', '{"apikey":null,"apikey":null}', '{"ApiKey":null}', '{"apikey":{}}',
		'{"apikey":[]}', '{"apikey":false}', '{"apikey":0}', '{"apikey":""}', '["apikey"]'] {
		if _ := deserialize_auth_mode(&invalid) {
			assert false, 'invalid auth mode accepted: ${invalid}'
		}
	}
}

fn test_serde_enum_strings_reject_invalid_utf8() {
	invalid := [u8(`"`), 255, `"`].bytestr()
	if _ := deserialize_plan_type(&invalid) {
		assert false, 'unknown plan strings must still be valid UTF-8'
	}
	invalid_name := '{${invalid}:null}'
	if _ := deserialize_plan_type(&invalid_name) {
		assert false, 'variant names must be valid UTF-8'
	}
}

fn test_protocol_auth_borrows_heap_owned_values() ! {
	$if ownership ? {
		raw := 'Custom-Plan'.to_owned()
		plan := PlanType.from_raw_value(&raw)
		wire := '"Custom-Plan"'.to_owned()
		known_wire := '{"education":null}'.to_owned()
		error_message := 'refresh failed'.to_owned()
		err := RefreshTokenFailedError.new(.revoked, error_message)
		for _ in 0 .. 3 {
			assert plan.serialize_json()! == wire
			assert deserialize_plan_type(&wire)! == plan
			assert plan.clone() == plan
			assert deserialize_plan_type(&known_wire)! == PlanType(KnownPlan.edu)
			assert err.msg() == 'refresh failed'
			assert err.str() == 'refresh failed'
			assert '${err}' == 'refresh failed'
			assert err.clone() == err
		}
		assert raw == 'Custom-Plan'
		assert wire == '"Custom-Plan"'
		assert known_wire == '{"education":null}'
		assert err.message == 'refresh failed'
	}
}

fn test_refresh_failure_displays_its_message() {
	failure := RefreshTokenFailedError.new(.expired, 'token expired')
	assert failure.msg() == 'token expired'
	assert failure.str() == 'token expired'
	assert '${failure}' == 'token expired'
}
