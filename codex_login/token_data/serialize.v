module token_data

import encoding.utf8
import serde_json

fn serialize_string(text &string) !string {
	if !utf8.validate(text.str, text.len) {
		return error('invalid unicode code point')
	}
	return serde_json.quote_string(text)
}

pub fn (tokens &TokenData) serialize_json() !string {
	id_token := serialize_id_token(&tokens.id_token)!
	access := serialize_string(&tokens.access_token)!
	refresh := serialize_string(&tokens.refresh_token)!
	account := if value := tokens.account_id { serialize_string(&value)! } else { 'null' }
	return '{"id_token":${id_token},"access_token":${access},"refresh_token":${refresh},"account_id":${account}}'
}

pub fn (info &IdTokenInfo) serialize_json() !string {
	email := if value := info.email { serialize_string(&value)! } else { 'null' }
	plan := if value := info.chatgpt_plan_type { value.serialize_json()! } else { 'null' }
	user := if value := info.chatgpt_user_id { serialize_string(&value)! } else { 'null' }
	account := if value := info.chatgpt_account_id { serialize_string(&value)! } else { 'null' }
	raw := serialize_string(&info.raw_jwt)!
	return '{"email":${email},"chatgpt_plan_type":${plan},"chatgpt_user_id":${user},"chatgpt_account_id":${account},"chatgpt_account_is_fedramp":${info.chatgpt_account_is_fedramp},"raw_jwt":${raw}}'
}

pub fn (tokens &TokenData) clone() TokenData {
	return TokenData{
		id_token:      tokens.id_token.clone()
		access_token:  tokens.access_token.clone()
		refresh_token: tokens.refresh_token.clone()
		account_id:    if value := tokens.account_id { value.clone() } else { none }
	}
}

pub fn (info &IdTokenInfo) clone() IdTokenInfo {
	return IdTokenInfo{
		email:                      if value := info.email { value.clone() } else { none }
		chatgpt_plan_type:          if value := info.chatgpt_plan_type {
			value.clone()
		} else {
			none
		}
		chatgpt_user_id:            if value := info.chatgpt_user_id { value.clone() } else { none }
		chatgpt_account_id:         if value := info.chatgpt_account_id {
			value.clone()
		} else {
			none
		}
		chatgpt_account_is_fedramp: info.chatgpt_account_is_fedramp
		raw_jwt:                    info.raw_jwt.clone()
	}
}
