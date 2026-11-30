module token_data

import codex_protocol.auth
import encoding.utf8
import serde_json

// Explicit serde derives preserve map duplicates, unknown fields, positional
// struct sequences, and the distinction between absent, null, and wrong types.
fn struct_fields(value &serde_json.RawJsonValue, name &string, names &[]string, required_sequence int) ![]serde_json.RawJsonField {
	if value.text.len > 0 && value.text[0] == `{` {
		return value.object_fields()!
	}
	if value.text.len == 0 || value.text[0] != `[` {
		return error('invalid type: ${value.unexpected()}, expected struct ${*name}')
	}
	values := value.sequence_values()!
	if values.len < required_sequence {
		return error('invalid length ${values.len}, expected struct ${*name} with ${names.len} elements')
	}
	if values.len > names.len {
		return error('trailing characters')
	}
	mut fields := []serde_json.RawJsonField{cap: values.len}
	for index, item in values {
		fields << serde_json.RawJsonField{ name: names[index].clone(), value: item }
	}
	// Transfer the completed array once; V's ownership pass revisits mutable returns.
	result := fields
	return result
}

struct SeenFields {
mut:
	bits u32
}

fn visit_field(field &serde_json.RawJsonField, names &[]string, mut seen SeenFields) !int {
	if !utf8.validate(field.name.str, field.name.len) {
		return error('invalid unicode code point')
	}
	for index in 0 .. names.len {
		if field.name == names[index] {
			bit := u32(1) << index
			if seen.bits & bit != 0 {
				return error('duplicate field `${field.name}`')
			}
			seen.bits |= bit
			return index
		}
	}
	return -1
}

fn deserialize_string(value &serde_json.RawJsonValue) !string {
	text := value.string_owned()!
	if !utf8.validate(text.str, text.len) {
		return error('invalid unicode code point')
	}
	return text
}

fn deserialize_plan(value &serde_json.RawJsonValue) !auth.PlanType {
	if !utf8.validate(value.text.str, value.text.len) {
		return error('invalid unicode code point')
	}
	return auth.deserialize_plan_type(&value.text)!
}

fn deserialize_bool(value &serde_json.RawJsonValue) !bool {
	return match value.text {
		'true' { true }
		'false' { false }
		else { return error('invalid type: ${value.unexpected()}, expected a boolean') }
	}
}

fn deserialize_id_claims(value &serde_json.RawJsonValue) !IdClaims {
	names := ['email', 'https://api.openai.com/profile', 'https://api.openai.com/auth']
	type_name := 'IdClaims'
	fields := struct_fields(value, &type_name, &names, 0)!
	mut seen := SeenFields{}
	mut claims := IdClaims{}
	for index in 0 .. fields.len {
		field := &fields[index]
		key := visit_field(field, &names, mut seen)!
		if field.value.text == 'null' { continue }
		match key {
			0 { claims.email = deserialize_string(&field.value)! }
			1 { claims.profile = deserialize_profile_claims(&field.value)! }
			2 { claims.auth = deserialize_auth_claims(&field.value)! }
			else {}
		}
	}
	return IdClaims{ email: claims.email, profile: claims.profile, auth: claims.auth }
}

fn deserialize_profile_claims(value &serde_json.RawJsonValue) !ProfileClaims {
	names := ['email']
	type_name := 'ProfileClaims'
	fields := struct_fields(value, &type_name, &names, 0)!
	mut seen := SeenFields{}
	mut claims := ProfileClaims{}
	for index in 0 .. fields.len {
		field := &fields[index]
		key := visit_field(field, &names, mut seen)!
		if key == 0 && field.value.text != 'null' {
			claims.email = deserialize_string(&field.value)!
		}
	}
	return ProfileClaims{ email: claims.email }
}

fn deserialize_auth_claims(value &serde_json.RawJsonValue) !AuthClaims {
	names := ['chatgpt_plan_type', 'chatgpt_user_id', 'user_id', 'chatgpt_account_id',
		'chatgpt_account_is_fedramp']
	type_name := 'AuthClaims'
	fields := struct_fields(value, &type_name, &names, 0)!
	mut seen := SeenFields{}
	mut claims := AuthClaims{}
	for index in 0 .. fields.len {
		field := &fields[index]
		key := visit_field(field, &names, mut seen)!
		if key != 4 && field.value.text == 'null' { continue }
		match key {
			0 { claims.chatgpt_plan_type = deserialize_plan(&field.value)! }
			1 { claims.chatgpt_user_id = deserialize_string(&field.value)! }
			2 { claims.user_id = deserialize_string(&field.value)! }
			3 { claims.chatgpt_account_id = deserialize_string(&field.value)! }
			4 { claims.chatgpt_account_is_fedramp = deserialize_bool(&field.value)! }
			else {}
		}
	}
	return AuthClaims{
		chatgpt_plan_type:          claims.chatgpt_plan_type
		chatgpt_user_id:            claims.chatgpt_user_id
		user_id:                    claims.user_id
		chatgpt_account_id:         claims.chatgpt_account_id
		chatgpt_account_is_fedramp: claims.chatgpt_account_is_fedramp
	}
}

fn deserialize_standard_jwt_claims(value &serde_json.RawJsonValue) !StandardJwtClaims {
	names := ['exp']
	type_name := 'StandardJwtClaims'
	fields := struct_fields(value, &type_name, &names, 0)!
	mut seen := SeenFields{}
	mut claims := StandardJwtClaims{}
	for index in 0 .. fields.len {
		field := &fields[index]
		key := visit_field(field, &names, mut seen)!
		if key == 0 && field.value.text != 'null' {
			// StandardJwtClaims derives Option<i64> directly from SliceRead.
			// Its typed visitor rejects floating -0 before any Value conversion
			// could canonicalize that arbitrary-precision spelling to integer 0.
			claims.exp = serde_json.deserialize_i64(&field.value.text)!
		}
	}
	return claims
}

fn deserialize_account_user_claims(value &serde_json.RawJsonValue) !AccountUserClaims {
	names := ['https://api.openai.com/auth']
	type_name := 'AccountUserClaims'
	fields := struct_fields(value, &type_name, &names, 1)!
	mut seen := SeenFields{}
	mut claims := AccountUserClaims{}
	for index in 0 .. fields.len {
		field := &fields[index]
		key := visit_field(field, &names, mut seen)!
		if key == 0 && field.value.text != 'null' {
			claims.auth = deserialize_account_user_auth_claims(&field.value)!
		}
	}
	return AccountUserClaims{ auth: claims.auth }
}

fn deserialize_account_user_auth_claims(value &serde_json.RawJsonValue) !AccountUserAuthClaims {
	names := ['chatgpt_account_user_id', 'chatgpt_account_id']
	type_name := 'AccountUserAuthClaims'
	fields := struct_fields(value, &type_name, &names, 2)!
	mut seen := SeenFields{}
	mut claims := AccountUserAuthClaims{}
	for index in 0 .. fields.len {
		field := &fields[index]
		key := visit_field(field, &names, mut seen)!
		if field.value.text == 'null' { continue }
		match key {
			0 { claims.chatgpt_account_user_id = deserialize_string(&field.value)! }
			1 { claims.chatgpt_account_id = deserialize_string(&field.value)! }
			else {}
		}
	}
	return AccountUserAuthClaims{ chatgpt_account_user_id: claims.chatgpt_account_user_id, chatgpt_account_id: claims.chatgpt_account_id }
}

pub fn TokenData.deserialize_json(text &string) !TokenData {
	value := serde_json.raw_json_value(text)!
	names := ['id_token', 'access_token', 'refresh_token', 'account_id']
	type_name := 'TokenData'
	fields := struct_fields(&value, &type_name, &names, 4)!
	mut seen := SeenFields{}
	mut id_token := IdTokenInfo{}
	mut access_token := ''
	mut refresh_token := ''
	mut account_id := ?string(none)
	for index in 0 .. fields.len {
		field := &fields[index]
		key := visit_field(field, &names, mut seen)!
		match key {
			0 { id_token = deserialize_id_token(&field.value)! }
			1 { access_token = deserialize_string(&field.value)! }
			2 { refresh_token = deserialize_string(&field.value)! }
			3 {
				if field.value.text != 'null' { account_id = deserialize_string(&field.value)! }
			}
			else {}
		}
	}
	for index in 0 .. 3 {
		if seen.bits & (u32(1) << index) == 0 {
			return error('missing field `${names[index]}`')
		}
	}
	return TokenData{ id_token: id_token, access_token: access_token, refresh_token: refresh_token, account_id: account_id }
}

pub fn IdTokenInfo.deserialize_json(text &string) !IdTokenInfo {
	value := serde_json.raw_json_value(text)!
	names := ['email', 'chatgpt_plan_type', 'chatgpt_user_id', 'chatgpt_account_id',
		'chatgpt_account_is_fedramp', 'raw_jwt']
	type_name := 'IdTokenInfo'
	fields := struct_fields(&value, &type_name, &names, 6)!
	mut seen := SeenFields{}
	mut email := ?string(none)
	mut plan := ?auth.PlanType(none)
	mut user_id := ?string(none)
	mut account_id := ?string(none)
	mut fedramp := false
	mut raw_jwt := ''
	for index in 0 .. fields.len {
		field := &fields[index]
		key := visit_field(field, &names, mut seen)!
		if key < 4 && field.value.text == 'null' { continue }
		match key {
			0 { email = deserialize_string(&field.value)! }
			1 { plan = deserialize_plan(&field.value)! }
			2 { user_id = deserialize_string(&field.value)! }
			3 { account_id = deserialize_string(&field.value)! }
			4 { fedramp = deserialize_bool(&field.value)! }
			5 { raw_jwt = deserialize_string(&field.value)! }
			else {}
		}
	}
	for index in 4 .. 6 {
		if seen.bits & (u32(1) << index) == 0 {
			return error('missing field `${names[index]}`')
		}
	}
	return IdTokenInfo{ email: email, chatgpt_plan_type: plan, chatgpt_user_id: user_id, chatgpt_account_id: account_id, chatgpt_account_is_fedramp: fedramp, raw_jwt: raw_jwt }
}
