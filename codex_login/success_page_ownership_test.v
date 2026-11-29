module codex_login

import base64
import url

fn success_page_owned(input string) string {
	$if ownership ? {
		return input.to_owned()
	}
	return input.clone()
}

fn success_page_token(payload &string) string {
	bytes := payload.bytes()
	return 'e30.${base64.url_safe_no_pad.encode(&bytes)}.sig'
}

fn test_success_page_repeated_borrows_preserve_hosted_url_query_and_fragment_owner() {
	input := success_page_owned('https://chatgpt.com/codex/open-app?discard=old#section')
	page := LoginSuccessPage{ kind: .hosted, url: url.Url.parse(&input) or { panic(err) }, app_brand: .codex }
	clone := page.clone()
	jwt := success_page_owned('e30.eyJodHRwczovL2FwaS5vcGVuYWkuY29tL2F1dGgiOnt9fQ.sig')
	// The hosted branch never decodes this access token upstream.
	access := success_page_owned('not-a-jwt')
	for _ in 0 .. 2 {
		redirect := compose_success_url(1455, &default_issuer, &jwt, &access, true, &page)
		assert redirect == LoginSuccessRedirect{ kind: .hosted, url: 'https://chatgpt.com/codex/open-app?source=login&app_brand=codex#section'.clone() }
		assert page == clone
		assert page.url.to_string() == input
	}
	assert clone.url.to_string() == input
	assert input == 'https://chatgpt.com/codex/open-app?discard=old#section'
	assert jwt == 'e30.eyJodHRwczovL2FwaS5vcGVuYWkuY29tL2F1dGgiOnt9fQ.sig'
	assert access == 'not-a-jwt'
}

fn test_success_page_local_parameters_preserve_order_defaults_and_rfc3986_encoding() {
	payload := success_page_owned('{"https://api.openai.com/auth":{"organization_id":"org +&é","project_id":"proj/~","completed_platform_onboarding":true,"is_org_owner":true}}')
	access_payload := success_page_owned('{"https://api.openai.com/auth":{"chatgpt_plan_type":"team +"}}')
	id_token := success_page_token(&payload)
	access_token := success_page_token(&access_payload)
	issuer := success_page_owned('https://other.example.com')
	page := LoginSuccessPage.default()
	for _ in 0 .. 2 {
		redirect := compose_success_url(1234, &issuer, &id_token, &access_token, false, &page)
		assert redirect == LoginSuccessRedirect{
			kind: .local
			url:  'http://localhost:1234/success?id_token=${id_token}&needs_setup=false&org_id=org%20%2B%26%C3%A9&project_id=proj%2F~&plan_type=team%20%2B&platform_url=https%3A%2F%2Fplatform.api.openai.org'
		}
	}
	assert payload.contains('org +&é')
	assert access_payload.contains('team +')
	assert issuer == 'https://other.example.com'
}

fn test_success_page_jwt_extra_segments_and_failure_branches() {
	payload := success_page_owned('{"https://api.openai.com/auth":{"organization_id":"org_123"}}')
	jwt := success_page_token(&payload)
	extra := '${jwt}.extra'
	for _ in 0 .. 2 {
		claims := jwt_auth_claims(&extra)
		assert claims.len == 1
		value := unsafe { &(claims['organization_id'] or { panic('organization missing') }) }
		assert *value.as_str().value == 'org_123'
	}
	assert extra.ends_with('.sig.extra')
	invalid := ['bad', '.e30.sig', 'e30..sig', 'e30.e30.', 'e30.!bad.sig', 'e30.ew.sig', 'e30.e30.sig']
	for index in 0 .. invalid.len {
		assert jwt_auth_claims(&invalid[index]).len == 0
	}
	// Auth must be an object, including after successfully parsing JSON.
	wrong_auth := '{"https://api.openai.com/auth":[]}'
	wrong_jwt := success_page_token(&wrong_auth)
	assert jwt_auth_claims(&wrong_jwt).len == 0
}

struct SuccessPageDebugRecorder {
mut:
	seen []string
	fail bool
}

fn (mut recorder SuccessPageDebugRecorder) write_str(value &string) ! {
	if recorder.fail { return error('formatter failed') }
	recorder.seen << value.clone()
}

fn (mut recorder SuccessPageDebugRecorder) debug_struct_field2_finish(name &string, url_name &string, value &url.Url, brand_name &string, brand &LoginSuccessPageBrand) ! {
	if recorder.fail { return error('formatter failed') }
	recorder.seen << name.clone()
	recorder.seen << url_name.clone()
	recorder.seen << value.to_string()
	recorder.seen << brand_name.clone()
	brand.debug_fmt(mut recorder)!
}

fn (mut recorder SuccessPageDebugRecorder) debug_tuple_field1_finish(name &string, value &string) ! {
	if recorder.fail { return error('formatter failed') }
	recorder.seen << name.clone()
	recorder.seen << value.clone()
}

fn test_success_page_derived_traits_preserve_variant_fields_and_formatter_errors() {
	page := LoginSuccessPage{ kind: .hosted, url: url.Url.parse(&codex_open_app_url) or { panic(err) }, app_brand: .chatgpt }
	local := LoginSuccessPage.default()
	redirect := LoginSuccessRedirect{ kind: .hosted, url: success_page_owned('https://example.com') }
	for _ in 0 .. 2 {
		assert page.clone() == page
		assert local.clone() == local
		assert page != local
		assert LoginSuccessPageBrand.codex.clone() == .codex
		mut recorder := SuccessPageDebugRecorder{}
		page.debug_fmt(mut recorder) or { panic(err) }
		local.debug_fmt(mut recorder) or { panic(err) }
		redirect.debug_fmt(mut recorder) or { panic(err) }
		assert recorder.seen == ['Hosted', 'url', codex_open_app_url, 'app_brand', 'Chatgpt', 'Local',
			'Hosted', 'https://example.com']
	}
	mut failing := SuccessPageDebugRecorder{ fail: true }
	page.debug_fmt(mut failing) or {
		assert err.msg() == 'formatter failed'
		assert page.url.to_string() == codex_open_app_url
		assert redirect.url == 'https://example.com'
		return
	}
	assert false
}
