module codex_http_client

// Translated from the inline test in http-client/src/chatgpt_hosts.rs.
fn test_recognizes_chatgpt_hosts_without_suffix_tricks() {
	for host in ['chatgpt.com', 'foo.chatgpt.com', 'staging.chatgpt.com', 'chat.openai.com',
		'chatgpt-staging.com', 'api.chatgpt-staging.com'] {
		assert is_allowed_chatgpt_host(&host)
	}
	for host in ['evilchatgpt.com', 'chatgpt.com.evil.example', 'api.openai.com', 'foo.chat.openai.com'] {
		assert !is_allowed_chatgpt_host(&host)
	}
}

fn test_chatgpt_host_check_borrows_without_normalizing() {
	for original in ['chatgpt.com', 'api.chatgpt.com', 'CHATGPT.COM', 'chatgpt.com.',
		'https://chatgpt.com'] {
		mut host := original.clone()
		$if ownership ? {
			host = original.to_owned()
		}
		expected := original in ['chatgpt.com', 'api.chatgpt.com']
		assert is_allowed_chatgpt_host(&host) == expected
		assert is_allowed_chatgpt_host(&host) == expected
		assert host == original
	}
}
