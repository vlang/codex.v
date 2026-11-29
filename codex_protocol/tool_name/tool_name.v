module tool_name

// Translated from protocol/src/tool_name.rs at Codex
// 8e694e955ae02ca737230a5468c55d5847074072.

// Namespace used for top-level function and custom tools.
pub const default_function_namespace = 'functions'

// Identifies a callable tool, preserving the namespace split when the model
// provides one.
pub struct ToolName {
pub mut:
	name      string
	namespace ?string
}

// Rust's Into<String> arguments are owned V strings; callers converting a
// borrowed string use its explicit owned conversion, as From<&str> does below.
pub fn ToolName.new(namespace ?string, name string) ToolName {
	return ToolName{ name: name, namespace: namespace }
}

pub fn ToolName.plain(name string) ToolName {
	return ToolName{ name: name, namespace: none }
}

pub fn ToolName.namespaced(namespace string, name string) ToolName {
	return ToolName{ name: name, namespace: namespace }
}

pub fn (tool ToolName) with_default_namespace() ToolName {
	mut result := tool
	if namespace := result.namespace {
		if namespace.len == 0 { result.namespace = default_function_namespace.clone() }
	} else {
		result.namespace = default_function_namespace.clone()
	}
	return result
}

pub fn (tool &ToolName) is_default_namespace() bool {
	if namespace := tool.namespace {
		return namespace.len == 0 || namespace == default_function_namespace
	}
	return true
}

// V's Display equivalent returns owned text instead of writing to a borrowed
// formatter, requiring a clone when Rust simply writes the name's string slice.
pub fn (tool &ToolName) str() string {
	if namespace := tool.namespace {
		if tool.is_default_namespace() { return tool.name.clone() }
		return '${namespace}${tool.name}'
	}
	return tool.name.clone()
}

// V comparators represent Rust Ordering::{Less,Equal,Greater} as {-1,0,1}.
// Keep the source's tuple order: (namespace, Some(name)) or (name, None).
pub fn (tool &ToolName) cmp(other &ToolName) int {
	if namespace := tool.namespace {
		if other_namespace := other.namespace {
			if namespace < other_namespace { return -1 }
			if namespace > other_namespace { return 1 }
			if tool.name < other.name { return -1 }
			if tool.name > other.name { return 1 }
			return 0
		}
		if namespace < other.name { return -1 }
		if namespace > other.name { return 1 }
		return 1
	}
	if other_namespace := other.namespace {
		if tool.name < other_namespace { return -1 }
		if tool.name > other_namespace { return 1 }
		return -1
	}
	if tool.name < other.name { return -1 }
	if tool.name > other.name { return 1 }
	return 0
}

pub fn (tool &ToolName) partial_cmp(other &ToolName) ?int {
	return tool.cmp(other)
}

pub fn ToolName.from_string(name string) ToolName {
	return ToolName.plain(name)
}

pub fn ToolName.from_str(name &string) ToolName {
	return ToolName.plain(name.clone())
}

// Explicit equivalents of the source's Clone, PartialEq/Eq and ordering traits.
pub fn (tool &ToolName) clone() ToolName {
	if namespace := tool.namespace {
		return ToolName{ name: tool.name.clone(), namespace: namespace.clone() }
	}
	return ToolName{ name: tool.name.clone(), namespace: none }
}

pub fn (tool &ToolName) == (other &ToolName) bool {
	if tool.name != other.name { return false }
	if namespace := tool.namespace {
		if other_namespace := other.namespace { return namespace == other_namespace }
		return false
	}
	return other.namespace == none
}

pub fn (tool &ToolName) < (other &ToolName) bool {
	return tool.cmp(other) < 0
}

// Rust 1.95.0's derive(Hash) hashes struct fields in declaration order.
// String delegates to Hasher::write_str; Option hashes its isize discriminant
// (None = 0, Some = 1), then its payload. The caller supplies the hasher, so no
// new hashing algorithm or fixed digest is introduced by this V mapping.
pub fn (tool &ToolName) hash[H](mut state H) {
	state.write_str(&tool.name)
	if namespace := tool.namespace {
		state.write_isize(isize(1))
		state.write_str(&namespace)
	} else {
		state.write_isize(isize(0))
	}
}

// V cannot safely construct &?string. Retain the owner while representing
// Rust's shared &Option<String> for a formatter; no namespace value is copied.
pub struct BorrowedNamespace {
pub:
	owner &ToolName
}

// Rust 1.95.0's Debug derive uses this two-field formatter operation. A generic
// formatter keeps its Rust string/Option formatting and error propagation at
// the source boundary instead of substituting JSON or a new string escaper.
pub fn (tool &ToolName) debug_fmt[F](mut formatter F) ! {
	namespace := BorrowedNamespace{ owner: tool }
	type_name := 'ToolName'
	name_field := 'name'
	namespace_field := 'namespace'
	formatter.debug_struct_field2_finish(&type_name, &name_field, &tool.name, &namespace_field, &namespace)!
}
