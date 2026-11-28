module codex_login

fn test_token_data_reexport_retains_serde_clone_and_mutable_credentials() {
	json := '{"id_token":"h.e30.s","access_token":"access","refresh_token":"refresh","account_id":"account"}'
	mut tokens := TokenData.deserialize_json(&json)!
	assert tokens.id_token.raw_jwt == 'h.e30.s'
	copy := tokens.clone()
	tokens.access_token = 'new-access'.clone()
	tokens.id_token.chatgpt_account_id = 'workspace'.clone()
	assert copy.access_token == 'access'
	assert copy.id_token.chatgpt_account_id == none
	assert copy.serialize_json()! == json
}
