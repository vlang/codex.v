module token_data

import base64
import chrono
import codex_protocol.auth
import serde_json

struct Header {
	alg string
	typ string
}

fn (header &Header) serialize_json() !string {
	alg := serde_json.quote_string(&header.alg)
	typ := serde_json.quote_string(&header.typ)
	return '{"alg":${alg},"typ":${typ}}'
}

fn b64url_no_pad(bytes &[]u8) string {
	return base64.url_safe_no_pad.encode(bytes)
}

fn fake_jwt(payload serde_json.Value) string {
	header := Header{ alg: 'none', typ: 'JWT' }
	header_bytes := serde_json.to_vec(&header) or { panic(err) }
	payload_bytes := serde_json.to_vec(&payload) or { panic(err) }
	signature := 'sig'.bytes()
	header_b64 := b64url_no_pad(&header_bytes)
	payload_b64 := b64url_no_pad(&payload_bytes)
	signature_b64 := b64url_no_pad(&signature)
	return '${header_b64}.${payload_b64}.${signature_b64}'
}

fn test_id_token_info_parses_email_and_plan() {
	payload_json := '{"email":"user@example.com","https://api.openai.com/auth":{"chatgpt_plan_type":"pro"}}'
	payload := serde_json.from_str(&payload_json)!
	jwt := fake_jwt(payload)
	info := parse_chatgpt_jwt_claims(&jwt)!
	assert info.email? == 'user@example.com'
	assert info.get_chatgpt_plan_type()? == 'Pro'
}

fn test_id_token_info_parses_go_plan() {
	payload_json := '{"email":"user@example.com","https://api.openai.com/auth":{"chatgpt_plan_type":"go"}}'
	payload := serde_json.from_str(&payload_json)!
	jwt := fake_jwt(payload)
	info := parse_chatgpt_jwt_claims(&jwt)!
	assert info.email? == 'user@example.com'
	assert info.get_chatgpt_plan_type()? == 'Go'
}

fn test_id_token_info_parses_hc_plan_as_enterprise() {
	payload_json := '{"email":"user@example.com","https://api.openai.com/auth":{"chatgpt_plan_type":"hc"}}'
	payload := serde_json.from_str(&payload_json)!
	jwt := fake_jwt(payload)
	info := parse_chatgpt_jwt_claims(&jwt)!
	assert info.email? == 'user@example.com'
	assert info.get_chatgpt_plan_type()? == 'Enterprise'
	assert info.is_workspace_account() == true
}

fn test_id_token_info_parses_ent26_plan() {
	payload_json := '{"email":"user@example.com","https://api.openai.com/auth":{"chatgpt_plan_type":"ent26"}}'
	payload := serde_json.from_str(&payload_json)!
	jwt := fake_jwt(payload)
	info := parse_chatgpt_jwt_claims(&jwt)!
	assert info.get_chatgpt_plan_type()? == 'Enterprise'
	assert info.get_chatgpt_plan_type_raw()? == 'ent26'
	assert info.is_workspace_account() == true
}

fn test_id_token_info_parses_usage_based_business_plans() {
	self_payload_json := '{"email":"user@example.com","https://api.openai.com/auth":{"chatgpt_plan_type":"self_serve_business_usage_based"}}'
	self_payload := serde_json.from_str(&self_payload_json)!
	self_jwt := fake_jwt(self_payload)
	self_serve_business := parse_chatgpt_jwt_claims(&self_jwt)!
	assert self_serve_business.get_chatgpt_plan_type()? == 'Self Serve Business Usage Based'
	assert self_serve_business.get_chatgpt_plan_type_raw()? == 'self_serve_business_usage_based'
	assert self_serve_business.is_workspace_account() == true
	enterprise_payload_json := '{"email":"user@example.com","https://api.openai.com/auth":{"chatgpt_plan_type":"enterprise_cbp_usage_based"}}'
	enterprise_payload := serde_json.from_str(&enterprise_payload_json)!
	enterprise_jwt := fake_jwt(enterprise_payload)
	enterprise_cbp := parse_chatgpt_jwt_claims(&enterprise_jwt)!
	assert enterprise_cbp.get_chatgpt_plan_type()? == 'Enterprise CBP Usage Based'
	assert enterprise_cbp.get_chatgpt_plan_type_raw()? == 'enterprise_cbp_usage_based'
	assert enterprise_cbp.is_workspace_account() == true
}

fn test_id_token_info_parses_enterprise_cbp_automation_plan() {
	payload_json := '{"email":"service-account@example.com","https://api.openai.com/auth":{"chatgpt_plan_type":"enterprise_cbp_automation"}}'
	payload := serde_json.from_str(&payload_json)!
	jwt := fake_jwt(payload)
	info := parse_chatgpt_jwt_claims(&jwt)!
	assert info.get_chatgpt_plan_type()? == 'Enterprise (Automation)'
	assert info.get_chatgpt_plan_type_raw()? == 'enterprise_cbp_automation'
	assert info.is_workspace_account() == true
}

fn test_id_token_info_parses_self_serve_business_prolite_plan() {
	payload_json := '{"email":"user@example.com","https://api.openai.com/auth":{"chatgpt_plan_type":"self_serve_business_prolite"}}'
	payload := serde_json.from_str(&payload_json)!
	jwt := fake_jwt(payload)
	info := parse_chatgpt_jwt_claims(&jwt)!
	assert info.get_chatgpt_plan_type()? == 'Self Serve Business ProLite'
	assert info.get_chatgpt_plan_type_raw()? == 'self_serve_business_prolite'
	assert info.is_workspace_account() == true
}

fn test_id_token_info_handles_missing_fields() {
	payload_json := '{"sub":"123"}'
	payload := serde_json.from_str(&payload_json)!
	jwt := fake_jwt(payload)
	info := parse_chatgpt_jwt_claims(&jwt)!
	assert info.email == none
	assert info.get_chatgpt_plan_type() == none
	assert info.is_fedramp_account() == false
}

fn test_id_token_info_parses_fedramp_account_claim() {
	payload_json := '{"email":"user@example.com","https://api.openai.com/auth":{"chatgpt_account_id":"account-fed","chatgpt_account_is_fedramp":true}}'
	payload := serde_json.from_str(&payload_json)!
	jwt := fake_jwt(payload)
	info := parse_chatgpt_jwt_claims(&jwt)!
	assert info.chatgpt_account_id? == 'account-fed'
	assert info.is_fedramp_account() == true
}

fn test_jwt_expiration_parses_exp_claim() {
	payload_json := '{"exp":1700000000}'
	payload := serde_json.from_str(&payload_json)!
	jwt := fake_jwt(payload)
	expires_at := parse_jwt_expiration(&jwt)!
	assert expires_at.value? == chrono.DateTimeUtc.from_timestamp(1_700_000_000, 0)?
}

fn test_jwt_expiration_handles_missing_exp() {
	payload_json := '{"sub":"123"}'
	payload := serde_json.from_str(&payload_json)!
	jwt := fake_jwt(payload)
	expires_at := parse_jwt_expiration(&jwt)!
	assert expires_at.value == none
}

fn test_jwt_expiration_rejects_malformed_jwt() {
	jwt := 'not-a-jwt'
	if _ := parse_jwt_expiration(&jwt) {
		assert false, 'should fail'
	} else {
		assert err.msg() == 'invalid ID token format'
	}
}

fn test_workspace_account_detection_matches_workspace_plans() {
	workspace := IdTokenInfo{ chatgpt_plan_type: auth.PlanType(auth.KnownPlan.business) }
	assert workspace.is_workspace_account() == true
	personal := IdTokenInfo{ chatgpt_plan_type: auth.PlanType(auth.KnownPlan.pro) }
	assert personal.is_workspace_account() == false
	personal_lite := IdTokenInfo{ chatgpt_plan_type: auth.PlanType(auth.KnownPlan.pro_lite) }
	assert personal_lite.is_workspace_account() == false
}
