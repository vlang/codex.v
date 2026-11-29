module codex_login

import base64
import serde_json
import url

// All four source tests from login/src/success_page_tests.rs. The iterator
// loops are Rust Iterator::find; into_owned remains at the source boundary.
// A presence tag preserves Option<String> in iterator assertions. The pinned
// compiler emits an invalid string destructor for reassigned mutable ?string.
struct SuccessPageFoundString {
	has_value bool
	value     string
}

fn test_compose_success_url_uses_local_page_by_default() {
	jwt := 'e30.eyJodHRwczovL2FwaS5vcGVuYWkuY29tL2F1dGgiOnt9fQ.sig'
	page := LoginSuccessPage.default()
	redirect := compose_success_url( /*port*/
	1455, &default_issuer, &jwt, &jwt,
		/*codex_streamlined_login*/
		false, &page)
	if redirect.kind != .local { panic('expected local success redirect') }
	parsed := url.Url.parse(&redirect.url) or { panic('success URL should parse') }
	assert parsed.host_str() or { panic('host missing') } == 'localhost'
	assert *parsed.path() == '/success'
	key := 'codex_streamlined_login'
	mut pairs := parsed.query_pairs()
	mut found := false
	for {
		pair := pairs.next() or { break }
		if pair.key.equals(&key) {
			found = true
			break
		}
	}
	assert !found
}

fn test_compose_success_url_uses_streamlined_local_page_when_requested() {
	jwt := 'e30.eyJodHRwczovL2FwaS5vcGVuYWkuY29tL2F1dGgiOnt9fQ.sig'
	page := LoginSuccessPage.default()
	redirect := compose_success_url( /*port*/
	1455, &default_issuer, &jwt, &jwt,
		/*codex_streamlined_login*/
		true, &page)
	if redirect.kind != .local { panic('expected local success redirect') }
	parsed := url.Url.parse(&redirect.url) or { panic('success URL should parse') }
	key := 'codex_streamlined_login'
	mut pairs := parsed.query_pairs()
	mut found := SuccessPageFoundString{}
	for {
		pair := pairs.next() or { break }
		if pair.key.equals(&key) {
			found = SuccessPageFoundString{ has_value: true, value: pair.value.into_owned() }
			break
		}
	}
	assert found == SuccessPageFoundString{ has_value: true, value: 'true'.clone() }
}

fn test_compose_success_url_uses_hosted_page_when_requested() {
	jwt := 'e30.eyJodHRwczovL2FwaS5vcGVuYWkuY29tL2F1dGgiOnt9fQ.sig'
	page := LoginSuccessPage{
		kind:      .hosted
		url:       url.Url.parse(&codex_open_app_url) or { panic('open app URL should parse') }
		app_brand: .chatgpt
	}
	assert compose_success_url( /*port*/
	1455, &default_issuer, &jwt, &jwt,
		/*codex_streamlined_login*/
		false, &page) == LoginSuccessRedirect{
		kind: .hosted
		url:  'https://chatgpt.com/codex/open-app?source=login&app_brand=chatgpt'.clone()
	}
}

fn test_compose_success_url_keeps_setup_on_local_page() {
	encode := fn (bytes &[]u8) string { return base64.url_safe_no_pad.encode(bytes) }
	payload_json := serde_json.Value.object({
		'https://api.openai.com/auth': serde_json.Value.object({
			'completed_platform_onboarding': serde_json.Value.boolean(false)
			'is_org_owner':                  serde_json.Value.boolean(true)
			'organization_id':               serde_json.Value.string('org_123'.clone())
			'project_id':                    serde_json.Value.string('proj_123'.clone())
		})
	})
	payload_text := serde_json.to_string(&payload_json) or { panic('payload should serialize') }
	payload_bytes := payload_text.bytes()
	payload := encode(&payload_bytes)
	access_json := serde_json.Value.object({
		'https://api.openai.com/auth': serde_json.Value.object({
			'chatgpt_plan_type': serde_json.Value.string('team'.clone())
		})
	})
	access_text := serde_json.to_string(&access_json) or { panic('payload should serialize') }
	access_bytes := access_text.bytes()
	access_payload := encode(&access_bytes)
	id_token := 'e30.${payload}.sig'
	access_token := 'e30.${access_payload}.sig'
	page := LoginSuccessPage{
		kind:      .hosted
		url:       url.Url.parse(&codex_open_app_url) or { panic('open app URL should parse') }
		app_brand: .codex
	}
	redirect := compose_success_url( /*port*/
	1455, &default_issuer, &id_token, &access_token,
		/*codex_streamlined_login*/
		true, &page)
	if redirect.kind != .local { panic('expected local success redirect') }
	parsed := url.Url.parse(&redirect.url) or { panic('success URL should parse') }
	assert parsed.host_str() or { panic('host missing') } == 'localhost'
	assert *parsed.path() == '/success'
	key := 'needs_setup'
	mut pairs := parsed.query_pairs()
	mut found := SuccessPageFoundString{}
	for {
		pair := pairs.next() or { break }
		if pair.key.equals(&key) {
			found = SuccessPageFoundString{ has_value: true, value: pair.value.into_owned() }
			break
		}
	}
	assert found == SuccessPageFoundString{ has_value: true, value: 'true'.clone() }
}
