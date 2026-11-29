module auth

import serde_json
import tracing

// Translated from login/src/auth/util.rs at Codex 8e694e955ae02ca737230a5468c55d5847074072.
// V has no pub(crate) visibility; this function remains a login-crate helper.
pub fn try_parse_error_message(text &string) string {
	diagnostic := 'Parsing server error response: ${*text}'
	tracing.debug(&diagnostic)
	json := serde_json.from_str(text) or { serde_json.Value{} }
	error_key := 'error'
	error_value := json.get(&error_key)
	if error_value.has_value {
		message_key := 'message'
		message := error_value.value.get(&message_key)
		if message.has_value {
			message_str := message.value.as_str()
			if message_str.has_value {
				return message_str.value.clone()
			}
		}
	}
	if text.len == 0 {
		return 'Unknown error'
	}
	return text.clone()
}
