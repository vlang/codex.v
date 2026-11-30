module token_data

import base64
import serde_json

fn raw_claims_jwt(payload &string) string {
	bytes := payload.bytes()
	encoded := base64.url_safe_no_pad.encode(&bytes)
	return 'header.${encoded}.signature'
}

fn assert_claims_json_error(payload &string) {
	jwt := raw_claims_jwt(payload)
	if _ := parse_chatgpt_jwt_claims(&jwt) {
		assert false, 'accepted invalid claims ${*payload}'
	} else {
		assert err is IdTokenInfoError
		if err is IdTokenInfoError {
			assert err.kind == .json
		}
	}
}

fn test_claims_validate_optional_types_defaults_and_duplicates() {
	for payload in ['null', 'true', '"claims"', '{"email":false}', '{"email":null,"email":"duplicate"}',
		'{"https://api.openai.com/profile":{"email":4}}',
		'{"https://api.openai.com/profile":{"email":null,"email":null}}',
		'{"https://api.openai.com/auth":4}', '{"https://api.openai.com/auth":{"chatgpt_plan_type":4}}',
		'{"https://api.openai.com/auth":{"chatgpt_user_id":true}}',
		'{"https://api.openai.com/auth":{"user_id":[]}}',
		'{"https://api.openai.com/auth":{"chatgpt_account_id":{}}}',
		'{"https://api.openai.com/auth":{"chatgpt_account_is_fedramp":null}}',
		'{"https://api.openai.com/auth":{"chatgpt_account_is_fedramp":0}}',
		'{"https://api.openai.com/auth":{"user_id":"a","user_id":"b"}}'] {
		assert_claims_json_error(&payload)
	}
	for payload in ['{}', '[]', '[null]', '[null,null,[]]',
		'{"email":null,"https://api.openai.com/profile":null,"https://api.openai.com/auth":null}',
		'{"ignored":1e99999,"another":"\\ud800"}'] {
		jwt := raw_claims_jwt(&payload)
		info := parse_chatgpt_jwt_claims(&jwt)!
		assert info.email == none
		assert info.chatgpt_plan_type == none
		assert info.chatgpt_account_is_fedramp == false
		assert info.raw_jwt == jwt
	}
}

fn test_claims_preserve_precedence_unknown_plan_and_sequence_representation() {
	payload := '{"email":"","https://api.openai.com/profile":{"email":"fallback@example.com"},"https://api.openai.com/auth":{"chatgpt_plan_type":"PRO","chatgpt_user_id":"","user_id":"fallback","chatgpt_account_is_fedramp":true}}'
	jwt := raw_claims_jwt(&payload)
	info := parse_chatgpt_jwt_claims(&jwt)!
	assert info.email? == ''
	assert info.chatgpt_user_id? == ''
	assert info.get_chatgpt_plan_type()? == 'PRO'
	assert info.get_chatgpt_plan_type_raw()? == 'PRO'
	assert !info.is_workspace_account()
	assert info.is_fedramp_account()
	fallback_payload := '[null,["profile@example.com"],["business",null,"legacy-user","workspace",true]]'
	fallback_jwt := raw_claims_jwt(&fallback_payload)
	fallback := parse_chatgpt_jwt_claims(&fallback_jwt)!
	assert fallback.email? == 'profile@example.com'
	assert fallback.chatgpt_user_id? == 'legacy-user'
	assert fallback.chatgpt_account_id? == 'workspace'
	assert fallback.is_workspace_account()
	assert fallback.is_fedramp_account()
}

fn test_known_plan_unit_enum_object_uses_protocol_serde() {
	payload := '{"https://api.openai.com/auth":{"chatgpt_plan_type":{"hc":null}}}'
	jwt := raw_claims_jwt(&payload)
	info := parse_chatgpt_jwt_claims(&jwt)!
	assert info.get_chatgpt_plan_type()? == 'Enterprise'
	assert info.get_chatgpt_plan_type_raw()? == 'enterprise'
	assert info.is_workspace_account()
	for plan in ['{}', '{"unknown":null}', '{"HC":null}', '{"hc":false}', '{"hc":[]}', '{"hc":{}}',
		'{"hc":null,"hc":null}', '{"hc":null,"pro":null}'] {
		invalid := '{"https://api.openai.com/auth":{"chatgpt_plan_type":${plan}}}'
		assert_claims_json_error(&invalid)
	}
}

fn test_ordinary_and_membership_envelopes_remain_distinct() {
	payload := '{"exp":1700000000,"https://api.openai.com/auth":{"chatgpt_account_id":"account","chatgpt_account_user_id":"member"}}'
	jwt := raw_claims_jwt(&payload)
	account := 'account'
	assert parse_chatgpt_account_user_id(&jwt, &account)!.value? == 'member'
	for suffix in ['.', '.extra', '.extra.more'] {
		extra := '${jwt}${suffix}'
		assert parse_chatgpt_jwt_claims(&extra)!.raw_jwt == extra
		assert parse_jwt_expiration(&extra)!.value?.seconds == 1700000000
		if _ := parse_chatgpt_account_user_id(&extra, &account) {
			assert false, 'membership accepted extra JWT segments'
		} else {
			assert err.msg() == 'invalid ID token format'
		}
	}
	for invalid in ['', '.', '..', '.e30.signature', 'header..signature', 'header.e30.', 'header.e30'] {
		if _ := parse_chatgpt_jwt_claims(&invalid) {
			assert false, 'accepted invalid envelope'
		} else {
			assert err.msg() == 'invalid ID token format'
		}
	}
	invalid := 'not-a-jwt'
	for invalid_account in ['', ' account', 'account\u00a0', '\u2003account', 'account\u3000'] {
		assert parse_chatgpt_account_user_id(&invalid, &invalid_account)!.value == none
	}
}

fn test_membership_requires_matching_account_and_unpadded_unicode_identity() {
	account := 'account'
	for payload in ['{}', '{"https://api.openai.com/auth":null}', '{"https://api.openai.com/auth":{}}',
		'{"https://api.openai.com/auth":{"chatgpt_account_id":"different","chatgpt_account_user_id":"member"}}',
		'{"https://api.openai.com/auth":{"chatgpt_account_id":"account","chatgpt_account_user_id":""}}',
		'{"https://api.openai.com/auth":{"chatgpt_account_id":"account","chatgpt_account_user_id":" member"}}',
		'{"https://api.openai.com/auth":{"chatgpt_account_id":"account","chatgpt_account_user_id":"member\\u0085"}}'] {
		jwt := raw_claims_jwt(&payload)
		assert parse_chatgpt_account_user_id(&jwt, &account)!.value == none
	}
	malformed := '{"https://api.openai.com/auth":{"chatgpt_account_id":"account","chatgpt_account_user_id":7}}'
	jwt := raw_claims_jwt(&malformed)
	assert parse_chatgpt_jwt_claims(&jwt)!.chatgpt_account_id? == 'account'
	if _ := parse_chatgpt_account_user_id(&jwt, &account) {
		assert false, 'malformed optional membership accepted'
	} else {
		assert err is IdTokenInfoError
		if err is IdTokenInfoError {
			assert err.kind == .json
		}
	}
	for payload in ['[]', '{"https://api.openai.com/auth":[]}',
		'{"https://api.openai.com/auth":{"chatgpt_account_id":null,"chatgpt_account_id":null}}'] {
		bad := raw_claims_jwt(&payload)
		if _ := parse_chatgpt_account_user_id(&bad, &account) {
			assert false
		}
	}
}

fn test_expiration_preserves_integer_and_chrono_range_validation() {
	for exp in ['0', '-1', '-8334601228800', '8210266876799'] {
		payload := '{"exp":${exp}}'
		jwt := raw_claims_jwt(&payload)
		assert parse_jwt_expiration(&jwt)!.value?.seconds.str() == exp
	}
	for exp in ['null', '-8334601228801', '8210266876800', '-9223372036854775808', '9223372036854775807'] {
		payload := '{"exp":${exp}}'
		jwt := raw_claims_jwt(&payload)
		assert parse_jwt_expiration(&jwt)!.value == none
	}
	// Direct Option<i64> deserialization does not use ValueVisitor's private
	// Number-map representation or its arbitrary-precision -0 normalization.
	for exp in ['true', '"1700000000"', '1.0', '1e0', '-0', '9223372036854775808',
		'-9223372036854775809', '{"$serde_json::private::Number":"1"}', '{}', '[]'] {
		payload := '{"exp":${exp}}'
		jwt := raw_claims_jwt(&payload)
		if _ := parse_jwt_expiration(&jwt) {
			assert false, 'invalid exp ${exp}'
		}
	}
	duplicate := '{"exp":null,"exp":0}'
	jwt := raw_claims_jwt(&duplicate)
	if _ := parse_jwt_expiration(&jwt) {
		assert false, 'duplicate exp accepted'
	}
}

fn test_jwt_preserves_base64_error_category_and_details() {
	for invalid in ['header.e30=.signature', 'header.e31.signature', 'header.e30+.signature',
		'header.a.signature'] {
		if _ := parse_chatgpt_jwt_claims(&invalid) {
			assert false, 'accepted noncanonical base64'
		} else {
			assert err is IdTokenInfoError
			if err is IdTokenInfoError {
				assert err.kind == .base64
				assert err.cause is base64.DecodeError
			}
		}
	}
}

fn test_json_validates_utf8_only_when_the_serde_visitor_reads_strings() {
	for field in ['email', 'https://api.openai.com/profile'] {
		mut payload := '{"${field}":"'.bytes()
		payload << u8(255)
		payload << '"}'.bytes()
		encoded := base64.url_safe_no_pad.encode(&payload)
		jwt := 'h.${encoded}.s'
		if _ := parse_chatgpt_jwt_claims(&jwt) {
			assert false, 'invalid UTF-8 string accepted'
		}
	}
	mut ignored := '{"ignored":"'.bytes()
	ignored << u8(255)
	ignored << '"}'.bytes()
	encoded := base64.url_safe_no_pad.encode(&ignored)
	jwt := 'h.${encoded}.s'
	assert parse_chatgpt_jwt_claims(&jwt)!.email == none
}

fn test_token_data_serde_uses_raw_jwt_and_id_info_serde_uses_fields() {
	payload := '{"email":"user@example.com","https://api.openai.com/auth":{"chatgpt_plan_type":"pro","chatgpt_account_id":"account"}}'
	jwt := raw_claims_jwt(&payload)
	quoted_jwt := serde_json.quote_string(&jwt)
	json := '{"id_token":${quoted_jwt},"access_token":"access","refresh_token":"refresh"}'
	tokens := TokenData.deserialize_json(&json)!
	assert tokens.id_token.email? == 'user@example.com'
	assert tokens.account_id == none
	expected := '{"id_token":${quoted_jwt},"access_token":"access","refresh_token":"refresh","account_id":null}'
	assert tokens.serialize_json()! == expected
	info_json := tokens.id_token.serialize_json()!
	assert IdTokenInfo.deserialize_json(&info_json)! == tokens.id_token
	assert TokenData.deserialize_json(&expected)! == tokens
	sequence := '[${quoted_jwt},"access","refresh",null]'
	assert TokenData.deserialize_json(&sequence)! == tokens
	for invalid in ['{}', '{"id_token":null}', '{"id_token":${quoted_jwt}}',
		'{"id_token":${quoted_jwt},"access_token":null,"refresh_token":"r"}',
		'{"id_token":${quoted_jwt},"access_token":"a","refresh_token":"r","account_id":7}',
		'{"id_token":${quoted_jwt},"access_token":"a","access_token":"a","refresh_token":"r"}',
		'[${quoted_jwt},"access","refresh"]'] {
		if _ := TokenData.deserialize_json(&invalid) {
			assert false, 'invalid TokenData accepted'
		}
	}
	for invalid in ['{}', '{"raw_jwt":""}', '{"chatgpt_account_is_fedramp":false}',
		'{"raw_jwt":"","chatgpt_account_is_fedramp":null}', '[]'] {
		if _ := IdTokenInfo.deserialize_json(&invalid) {
			assert false, 'invalid IdTokenInfo accepted'
		}
	}
	malformed := '{"id_token":"not-a-jwt","access_token":"a","refresh_token":"r"}'
	if _ := TokenData.deserialize_json(&malformed) {
		assert false, 'malformed id_token accepted'
	} else {
		assert err !is IdTokenInfoError
		assert err.msg() == 'invalid ID token format'
	}
}

fn test_claims_and_tokens_borrow_owners_across_parsing_serializing_and_cloning() {
	payload := '{"email":"user@example.com","https://api.openai.com/auth":{"chatgpt_plan_type":"future-plan","chatgpt_user_id":"user","chatgpt_account_id":"account","chatgpt_account_user_id":"member"}}'
	mut jwt := raw_claims_jwt(&payload)
	mut account := 'account'
	$if ownership ? {
		jwt = jwt.to_owned()
		account = account.to_owned()
	}
	info := parse_chatgpt_jwt_claims(&jwt)!
	assert parse_chatgpt_jwt_claims(&jwt)! == info
	assert parse_chatgpt_account_user_id(&jwt, &account)!.value? == 'member'
	assert parse_chatgpt_account_user_id(&jwt, &account)!.value? == 'member'
	assert info.get_chatgpt_plan_type()? == 'future-plan'
	assert info.get_chatgpt_plan_type_raw()? == 'future-plan'
	first_clone := info.clone()
	second_clone := info.clone()
	assert first_clone == info
	assert second_clone == info
	assert info.raw_jwt == jwt
	assert account == 'account'
	tokens := TokenData{ id_token: info.clone(), access_token: 'access'.clone(), refresh_token: 'refresh'.clone(), account_id: account.clone() }
	first_json := tokens.serialize_json()!
	second_json := tokens.serialize_json()!
	assert first_json == second_json
	assert tokens.clone() == tokens
	assert TokenData.deserialize_json(&first_json)! == tokens
	assert tokens.id_token.raw_jwt == jwt
	mut replacement := tokens.clone()
	replacement.access_token = 'replacement-access'.clone()
	replacement.id_token.email = 'replacement@example.com'.clone()
	assert tokens.access_token == 'access'
	assert tokens.id_token.email? == 'user@example.com'
	assert replacement.id_token.raw_jwt == jwt
}

fn test_token_error_display_preserves_transparent_causes() {
	invalid := IdTokenInfoError{ kind: .invalid_format }
	assert invalid.str() == 'invalid ID token format'
	json := IdTokenInfoError{ kind: .json, cause: error('invalid unicode code point'.clone()) }
	assert json.str() == 'invalid unicode code point'
	assert json.msg() == 'invalid unicode code point'
	assert '${json}' == 'invalid unicode code point'
	base := IdTokenInfoError{ kind: .base64, cause: base64.DecodeError{ kind: .invalid_last_symbol, index: 2, symbol: `1` } }
	assert base.str() == 'Invalid last symbol 49, offset 2.'
	assert base.msg() == 'Invalid last symbol 49, offset 2.'
}
