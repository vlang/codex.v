module codex_protocol

import codex_protocol.agent_path
import codex_protocol.response_usage
import codex_protocol.thread_id

// protocol/src/lib.rs re-exports the source-owned identifier and metadata.
pub type AgentPath = agent_path.AgentPath

// Compatibility spelling for existing callers of the source's root constructor.
pub fn agent_path_root() AgentPath {
	return agent_path.AgentPath.root()
}

// V's alias interpolation otherwise adds a type wrapper. Forward the source
// Display representation explicitly, retaining its owned V string boundary.
pub fn (path &AgentPath) str() string {
	return path.as_str().clone()
}

// STUB: Response item IDs are validated by response_item_id.rs.
pub struct ResponseItemId {
pub:
	value string
}

// STUB: Response item ID constructor.
pub fn response_item_id_with_suffix(prefix string, suffix string) ResponseItemId {
	return ResponseItemId{ value: '${prefix}_${suffix}' }
}

// STUB: SanitizedGitUrl will redact credentials when sanitized_git_url.rs is translated.
pub struct SanitizedGitUrl {
pub:
	value string
}

// STUB: Session IDs are UUID-backed in session_id.rs.
pub struct SessionId {
pub:
	value string
}

// STUB: Display formatting belongs to session_id.rs.
pub fn (id &SessionId) str() string {
	return id.value
}

// STUB: ThreadId is re-exported from its eventual protocol/src/thread_id.rs owner.
pub type ThreadId = thread_id.ThreadId

// STUB: Display formatting belongs to thread_id.rs.
pub fn (id &ThreadId) str() string {
	return id.value.clone()
}

pub type ResponseUsageMetadata = response_usage.ResponseUsageMetadata
