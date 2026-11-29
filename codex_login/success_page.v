module codex_login

import base64
import serde_json
import url
import urlencoding

// Translated from login/src/success_page.rs at Codex
// 8e694e955ae02ca737230a5468c55d5847074072.
pub const codex_open_app_url = 'https://chatgpt.com/codex/open-app'

pub enum LoginSuccessPageKind {
	local
	hosted
}

// A tagged payload represents Rust's Local and Hosted { url, app_brand } variants.
pub struct LoginSuccessPage {
pub:
	kind      LoginSuccessPageKind
	url       url.Url
	app_brand LoginSuccessPageBrand
}

pub enum LoginSuccessPageBrand {
	codex
	chatgpt
}

fn (brand LoginSuccessPageBrand) as_str() string {
	return match brand {
		.codex { 'codex' }
		.chatgpt { 'chatgpt' }
	}
}

pub enum LoginSuccessRedirectKind {
	local
	hosted
}

pub struct LoginSuccessRedirect {
pub:
	kind LoginSuccessRedirectKind
	url  string
}

// Rust's private (key, String) vector items retain owned parameter values.
struct SuccessParam {
	key   string
	value string
}

pub fn compose_success_url(port u16, issuer &string, id_token &string, access_token &string, codex_streamlined_login bool, login_success_page &LoginSuccessPage) LoginSuccessRedirect {
	token_claims := jwt_auth_claims(id_token)
	empty := ''
	// Rust Map::get returns a shared reference. The map is immutable throughout
	// these narrowly scoped V map-address borrows; absence uses a shared null.
	null_value := serde_json.Value{}
	org_value := unsafe { &(token_claims['organization_id'] or { null_value }) }
	org_view := org_value.as_str()
	org_id := if org_view.has_value { org_view.value } else { &empty }
	project_value := unsafe { &(token_claims['project_id'] or { null_value }) }
	project_view := project_value.as_str()
	project_id := if project_view.has_value { project_view.value } else { &empty }
	completed_value := unsafe { &(token_claims['completed_platform_onboarding'] or { null_value }) }
	completed_onboarding := completed_value.as_bool() or { false }
	owner_value := unsafe { &(token_claims['is_org_owner'] or { null_value }) }
	is_org_owner := owner_value.as_bool() or { false }
	needs_setup := !completed_onboarding && is_org_owner
	if !needs_setup && login_success_page.kind == .hosted {
		mut success_url := login_success_page.url.clone()
		success_url.set_query(url.BorrowedString{})
		mut pairs := success_url.query_pairs_mut()
		source_key := 'source'
		source_value := 'login'
		brand_key := 'app_brand'
		brand := login_success_page.app_brand.as_str()
		pairs.append_pair(&source_key, &source_value)
		pairs.append_pair(&brand_key, &brand)
		return LoginSuccessRedirect{ kind: .hosted, url: success_url.into_string() }
	}

	access_claims := jwt_auth_claims(access_token)
	plan_value := unsafe { &(access_claims['chatgpt_plan_type'] or { null_value }) }
	plan_view := plan_value.as_str()
	plan_type := if plan_view.has_value { plan_view.value } else { &empty }
	platform_url := if *issuer == default_issuer {
		'https://platform.openai.com'
	} else {
		'https://platform.api.openai.org'
	}
	mut params := [
		SuccessParam{ key: 'id_token', value: id_token.clone() },
		SuccessParam{ key: 'needs_setup', value: needs_setup.str() },
		SuccessParam{ key: 'org_id', value: org_id.clone() },
		SuccessParam{ key: 'project_id', value: project_id.clone() },
		SuccessParam{ key: 'plan_type', value: plan_type.clone() },
		SuccessParam{ key: 'platform_url', value: platform_url.clone() },
	]
	if codex_streamlined_login {
		params << SuccessParam{ key: 'codex_streamlined_login', value: 'true'.clone() }
	}
	mut encoded_params := []string{cap: params.len}
	for param in params {
		encoded := urlencoding.encode(&param.value)
		encoded_params << '${param.key}=${*encoded.as_str()}'
	}
	query := encoded_params.join('&')
	return LoginSuccessRedirect{ kind: .local, url: 'http://localhost:${port}/success?${query}' }
}

pub fn jwt_auth_claims(jwt &string) map[string]serde_json.Value {
	parts := jwt.split('.')
	if parts.len < 3 || parts[0].len == 0 || parts[1].len == 0 || parts[2].len == 0 {
		eprintln('Invalid JWT format while extracting claims')
		return map[string]serde_json.Value{}
	}
	// split().next() is consumed only three times upstream; extra segments are
	// intentionally not rejected. The payload remains borrowed from its owner.
	bytes := base64.url_safe_no_pad.decode(&parts[1]) or {
		eprintln('Failed to base64url-decode JWT payload: ${err}')
		return map[string]serde_json.Value{}
	}
	value := serde_json.from_slice(&bytes) or {
		eprintln('Failed to parse JWT JSON payload: ${err}')
		return map[string]serde_json.Value{}
	}
	auth_name := 'https://api.openai.com/auth'
	claims_value := value.get(&auth_name)
	if claims_value.has_value {
		// get_mut/as_object_mut are used only to clone the object upstream;
		// the existing shared views observe that same unmodified owner.
		claims := claims_value.value.as_object()
		if claims.has_value { return claims.clone() }
	}
	eprintln("JWT payload missing expected 'https://api.openai.com/auth' object")
	return map[string]serde_json.Value{}
}

pub fn LoginSuccessPage.default() LoginSuccessPage {
	return LoginSuccessPage{ kind: .local }
}

pub fn (page &LoginSuccessPage) clone() LoginSuccessPage {
	if page.kind == .local { return LoginSuccessPage.default() }
	return LoginSuccessPage{ kind: .hosted, url: page.url.clone(), app_brand: page.app_brand }
}

pub fn (left &LoginSuccessPage) == (right &LoginSuccessPage) bool {
	if left.kind != right.kind { return false }
	if left.kind == .local { return true }
	return left.url == right.url && left.app_brand == right.app_brand
}

pub fn (brand LoginSuccessPageBrand) clone() LoginSuccessPageBrand {
	return brand
}

pub fn (left &LoginSuccessRedirect) == (right &LoginSuccessRedirect) bool {
	return left.kind == right.kind && left.url == right.url
}

// Generic formatter operations preserve Rust's derived Debug delegation and
// formatter error propagation, including Url's own Debug representation.
pub fn (page &LoginSuccessPage) debug_fmt[F](mut formatter F) ! {
	if page.kind == .local {
		name := 'Local'
		formatter.write_str(&name)!
		return
	}
	name := 'Hosted'
	url_name := 'url'
	brand_name := 'app_brand'
	formatter.debug_struct_field2_finish(&name, &url_name, &page.url, &brand_name, &page.app_brand)!
}

pub fn (brand LoginSuccessPageBrand) debug_fmt[F](mut formatter F) ! {
	name := match brand {
		.codex { 'Codex' }
		.chatgpt { 'Chatgpt' }
	}
	formatter.write_str(&name)!
}

pub fn (redirect &LoginSuccessRedirect) debug_fmt[F](mut formatter F) ! {
	name := if redirect.kind == .local { 'Local' } else { 'Hosted' }
	formatter.debug_tuple_field1_finish(&name, &redirect.url)!
}
