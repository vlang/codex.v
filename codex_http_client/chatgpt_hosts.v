module codex_http_client

// Translated from http-client/src/chatgpt_hosts.rs at Codex 8e694e955ae02ca737230a5468c55d5847074072.

// V constants are module-scoped; these are the function-local Rust constant slices.
const exact_chatgpt_hosts = ['chatgpt.com', 'chat.openai.com', 'chatgpt-staging.com']
const chatgpt_subdomain_suffixes = ['.chatgpt.com', '.chatgpt-staging.com']

// Returns whether `host` is one of the ChatGPT hosts Codex is allowed to treat
// as first-party ChatGPT HTTP traffic.
pub fn is_allowed_chatgpt_host(host &string) bool {
	if *host in exact_chatgpt_hosts {
		return true
	}
	for suffix in chatgpt_subdomain_suffixes {
		if host.ends_with(suffix) {
			return true
		}
	}
	return false
}
