module agent_path

// Translated from protocol/src/agent_path.rs at Codex
// 8e694e955ae02ca737230a5468c55d5847074072.
// The source's JsonSchema(with = String) and TS(type = string) declarations
// describe the same string representation as Serialize/Deserialize below.
// Schema and TypeScript generator runtimes have not been translated.
@[noinit]
pub struct AgentPath {
	value string
}

pub const root = '/root'
pub const morpheus = '/morpheus'
const root_segment = 'root'

pub fn AgentPath.root() AgentPath {
	return AgentPath{ value: root.clone() }
}

pub fn AgentPath.morpheus() AgentPath {
	return AgentPath{ value: morpheus.clone() }
}

pub fn AgentPath.from_string(path string) !AgentPath {
	validate_absolute_path(&path)!
	return AgentPath{ value: path }
}

pub fn (path &AgentPath) as_str() &string {
	return &path.value
}

pub fn (path &AgentPath) is_root() bool {
	return *path.as_str() == root
}

// Rust returns a borrowed substring. V returns an owned string at this boundary;
// the AgentPath owner is retained, including when the result is used repeatedly.
pub fn (path &AgentPath) name() string {
	if path.is_root() {
		return root_segment.clone()
	}
	segment := path.value.all_after_last('/')
	if segment.len > 0 {
		return segment
	}
	return root_segment.clone()
}

pub fn (path &AgentPath) join(agent_name &string) !AgentPath {
	validate_agent_name(agent_name)!
	return AgentPath.from_string('${path.value}/${*agent_name}')
}

pub fn (path &AgentPath) resolve(reference &string) !AgentPath {
	if reference.len == 0 {
		return error('agent path must not be empty')
	}
	if *reference == root {
		return AgentPath.root()
	}
	if reference.starts_with('/') {
		return AgentPath.try_from_str(reference)
	}
	validate_relative_reference(reference)!
	return AgentPath.from_string('${path.value}/${*reference}')
}

pub fn AgentPath.try_from_string(value string) !AgentPath {
	return AgentPath.from_string(value)
}

pub fn AgentPath.try_from_str(value &string) !AgentPath {
	return AgentPath.from_string(value.clone())
}

// From<AgentPath> for String consumes the newtype and transfers its string.
pub fn (path AgentPath) into_string() string {
	return path.value
}

pub fn AgentPath.from_str(value &string) !AgentPath {
	return AgentPath.try_from_str(value)
}

pub fn (path &AgentPath) as_ref() &string {
	return path.as_str()
}

pub fn (path &AgentPath) deref() &string {
	return path.as_str()
}

// V's Display equivalent constructs owned text instead of writing a borrowed
// string to a formatter. The clone is the owned return boundary.
pub fn (path &AgentPath) str() string {
	return path.value.clone()
}

// Retain the source Display formatter operation and its error propagation.
pub fn (path &AgentPath) display_fmt[F](mut formatter F) ! {
	formatter.write_str(path.as_str())!
}

fn validate_agent_name(agent_name &string) ! {
	if agent_name.len == 0 {
		return error('agent_name must not be empty')
	}
	if *agent_name == root_segment {
		return error('agent_name `root` is reserved')
	}
	if *agent_name == '.' || *agent_name == '..' {
		return error('agent_name `${*agent_name}` is reserved')
	}
	if agent_name.contains('/') {
		return error('agent_name must not contain `/`')
	}
	for ch in agent_name.runes() {
		if !((ch >= `a` && ch <= `z`) || (ch >= `0` && ch <= `9`) || ch == `_`) {
			return error('agent_name must use only lowercase letters, digits, and underscores')
		}
	}
}

fn validate_absolute_path(path &string) ! {
	if *path == morpheus {
		return
	}
	if !path.starts_with('/') {
		return error('absolute agent paths must start with `/root` or be `/morpheus`')
	}
	stripped := (*path)[1..]
	segments := stripped.split('/')
	if segments.len == 0 {
		return error('absolute agent path must not be empty')
	}
	if segments[0] != root_segment {
		return error('absolute agent paths must start with `/root` or be `/morpheus`')
	}
	if stripped.ends_with('/') {
		return error('absolute agent path must not end with `/`')
	}
	for index in 1 .. segments.len {
		validate_agent_name(&segments[index])!
	}
}

fn validate_relative_reference(reference &string) ! {
	if reference.ends_with('/') {
		return error('relative agent path must not end with `/`')
	}
	segments := reference.split('/')
	for index in 0 .. segments.len {
		validate_agent_name(&segments[index])!
	}
}

// Explicit V mappings of the source's single-field Clone and comparison derives.
pub fn (path &AgentPath) clone() AgentPath {
	return AgentPath{ value: path.value.clone() }
}

pub fn (path &AgentPath) == (other &AgentPath) bool {
	return path.value == other.value
}

pub fn (path &AgentPath) < (other &AgentPath) bool {
	return path.value < other.value
}

pub fn (path &AgentPath) cmp(other &AgentPath) int {
	if path.value < other.value { return -1 }
	if path.value > other.value { return 1 }
	return 0
}

pub fn (path &AgentPath) partial_cmp(other &AgentPath) ?int {
	return path.cmp(other)
}

// Rust 1.95.0's newtype Hash derive delegates its String field to write_str.
// Keeping the caller's hasher avoids substituting a different hash algorithm.
pub fn (path &AgentPath) hash[H](mut state H) {
	state.write_str(&path.value)
}

// Rust 1.95.0's Debug derive calls this one-field tuple formatter operation.
pub fn (path &AgentPath) debug_fmt[F](mut formatter F) ! {
	type_name := 'AgentPath'
	formatter.debug_tuple_field1_finish(&type_name, &path.value)!
}
