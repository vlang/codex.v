module dynamic_tools

import serde_json
import std_iter

// Translated from protocol/src/dynamic_tools.rs at Codex
// 8e694e955ae02ca737230a5468c55d5847074072. The source's public declarations
// derive Debug, Clone, Serialize, Deserialize, PartialEq, JsonSchema and TS.
// The concrete runtime derives are expanded in this module. JsonSchema/TS
// retain the same camelCase fields and `type` tags; their generator runtimes
// are separate from this runtime translation.

pub enum DynamicToolSpecKind {
	function
	namespace
}

// The tag selects the active payload, corresponding to Rust's two variants.
// Equality, cloning, serialization and Debug inspect only that payload.
// Source TS metadata: tag = "type", export_to = "v2/".
pub struct DynamicToolSpec {
pub mut:
	kind      DynamicToolSpecKind
	function  DynamicToolFunctionSpec
	namespace DynamicToolNamespaceSpec
}

// Source TS metadata: export_to = "v2/".
pub struct DynamicToolFunctionSpec {
pub mut:
	name         string
	description  string
	input_schema serde_json.Value
	// serde(default, skip_serializing_if = "std::ops::Not::not").
	defer_loading bool
}

// Source TS metadata: export_to = "v2/".
pub struct DynamicToolNamespaceSpec {
pub mut:
	name        string
	description string
	tools       []DynamicToolNamespaceTool
}

// The source has exactly one variant, Function(DynamicToolFunctionSpec).
// Source TS metadata: tag = "type", export_to = "v2/".
pub struct DynamicToolNamespaceTool {
pub mut:
	function DynamicToolFunctionSpec
}

pub struct DynamicToolCallRequest {
pub:
	call_id string
	turn_id string
	// serde(default) supplies zero when absent; null is not an integer.
	started_at_ms i64
	// serde(default), without skip_serializing_if: None serializes as null.
	namespace ?string
	tool      string
	arguments serde_json.Value
}

pub struct DynamicToolResponse {
pub:
	content_items []DynamicToolCallOutputContentItem
	success       bool
}

// Former flat `SessionMeta` shape, including the old `exposeToContext` flag.
// Kept so new builds can resume sessions written before explicit namespaces.
struct LegacyDynamicToolSpec {
	namespace         ?string
	name              string
	description       string
	input_schema      serde_json.Value
	defer_loading     ?bool
	expose_to_context ?bool
}

// V's named tuple preserves the two owned members of Rust's
// (Option<String>, DynamicToolFunctionSpec).
pub struct NamespacedDynamicTool {
pub:
	namespace ?string
	function  DynamicToolFunctionSpec
}

pub fn normalize_dynamic_tool_specs(values []serde_json.Value) ![]DynamicToolSpec {
	mut has_legacy_format := false
	mut has_canonical_format := false
	tools_key := 'tools'
	type_key := 'type'
	for index in 0 .. values.len {
		value := &values[index]
		if has_legacy_fields(value) {
			has_legacy_format = true
		} else {
			tools := value.get(&tools_key)
			if tools.has_value && tools.value.is_array() {
				for tool_index in 0 .. tools.value.array_len()! {
					tool := tools.value.get_index(tool_index)
					if has_legacy_fields(tool.value) {
						has_legacy_format = true
						break
					}
				}
			}
		}
		if value.get(&type_key).has_value { has_canonical_format = true }
	}
	if has_legacy_format && has_canonical_format {
		return error('dynamic tools must use either canonical or legacy format consistently')
	}
	mut values_iter := std_iter.owned_array(values).into_iter()
	if !has_legacy_format {
		mut tools := []DynamicToolSpec{}
		for {
			value := values_iter.next() or { break }
			tools << DynamicToolSpec.from_value(value)!
		}
		return tools
	}
	mut tools := []NamespacedDynamicTool{}
	for {
		value := values_iter.next() or { break }
		tool := legacy_dynamic_tool_from_field(FieldValue(value))!
		function := DynamicToolFunctionSpec{
			name:          tool.name
			description:   tool.description
			input_schema:  tool.input_schema
			defer_loading: tool.defer_loading or {
				if visible := tool.expose_to_context { !visible } else { false }
			}
		}
		tools << NamespacedDynamicTool{ namespace: tool.namespace, function: function }
	}
	return group_dynamic_tools_by_namespace(tools)
}

// The closure in normalize_dynamic_tool_specs has shared borrows throughout.
fn has_legacy_fields(value &serde_json.Value) bool {
	namespace_key := 'namespace'
	expose_key := 'exposeToContext'
	type_key := 'type'
	return value.get(&namespace_key).has_value || value.get(&expose_key).has_value
		|| !value.get(&type_key).has_value
}

pub fn group_dynamic_tools_by_namespace(tools []NamespacedDynamicTool) []DynamicToolSpec {
	mut grouped_tools := []DynamicToolSpec{cap: tools.len}
	mut namespace_indices := map[string]int{}
	mut tools_iter := std_iter.owned_array(tools).into_iter()
	for {
		tool := tools_iter.next() or { break }
		namespace := tool.namespace or {
			grouped_tools << DynamicToolSpec{ kind: .function, function: tool.function }
			continue
		}
		function := DynamicToolNamespaceTool{ function: tool.function }
		if index := namespace_indices[namespace] {
			append_namespace_tool(mut grouped_tools[index], function)
			continue
		}
		namespace_indices[namespace.clone()] = grouped_tools.len
		grouped_tools << DynamicToolSpec{
			kind:      .namespace
			namespace: DynamicToolNamespaceSpec{
				name:        namespace
				description: ''
				tools:       [function]
			}
		}
	}
	return grouped_tools
}

// The Rust match borrows one mutable Vec element before pushing into its
// namespace's tools. A mut parameter retains that borrow in V without moving
// the containing array during a nested indexed append.
fn append_namespace_tool(mut grouped DynamicToolSpec, function DynamicToolNamespaceTool) {
	if grouped.kind != .namespace {
		panic('namespace index must point to a namespace')
	}
	grouped.namespace.tools << function
}

// V does not combine ! and ? return types. This owned wrapper preserves
// Result<Option<Vec<DynamicToolSpec>>, Error>, including Some(empty Vec).
pub struct OptionalDynamicToolSpecs {
pub:
	has_value bool
	tools     []DynamicToolSpec
}

// Concrete JSON entry for the source's Deserialize-with visitor. The initial
// Option<Vec<Value>> deserialize intentionally buffers JSON values before the
// legacy/canonical format check, exactly as the Rust implementation does.
pub fn deserialize_dynamic_tool_specs(text &string) !OptionalDynamicToolSpecs {
	value := serde_json.from_str(text)!
	if value.is_null() { return OptionalDynamicToolSpecs{} }
	variant := value.into_variant()
	if variant is serde_json.Array {
		mut values := []serde_json.Value{}
		mut iter := variant.into_iter()
		for {
			item := iter.next() or { break }
			values << item
		}
		return OptionalDynamicToolSpecs{ has_value: true, tools: normalize_dynamic_tool_specs(values)! }
	}
	return error('invalid type, expected a sequence')
}
