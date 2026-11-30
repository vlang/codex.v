module codex_protocol

import codex_protocol.agent_path
import codex_protocol.response_item_id
import codex_protocol.response_usage
import codex_protocol.session_id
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

pub type ResponseItemId = response_item_id.ResponseItemId

// Compatibility spelling of the source's associated constructor. The string
// suffix is borrowed, as in existing source calls to with_suffix(prefix, &str).
pub fn response_item_id_with_suffix(prefix &string, suffix &string) ResponseItemId {
	return response_item_id.ResponseItemId.with_suffix(prefix, suffix)
}

pub fn (id &ResponseItemId) str() string {
	return id.as_str().clone()
}

// STUB: SanitizedGitUrl will redact credentials when sanitized_git_url.rs is translated.
pub struct SanitizedGitUrl {
pub:
	value string
}

pub type SessionId = session_id.SessionId

pub fn (id SessionId) str() string {
	return id.uuid.str()
}

pub type ThreadId = thread_id.ThreadId

pub type RolloutId = thread_id.ThreadId

pub fn (id RolloutId) str() string {
	return id.uuid.str()
}

pub fn (id ThreadId) str() string {
	return id.uuid.str()
}

pub type ResponseUsageMetadata = response_usage.ResponseUsageMetadata

// Compatibility spelling for existing root-module callers. Parsing now always
// delegates to the source-owned UUID validation, without trimming the input.
pub fn thread_id_from_string(value &string) !ThreadId {
	return thread_id.ThreadId.from_string(value)
}
