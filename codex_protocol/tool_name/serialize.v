module tool_name

import serde_json

// Explicit Serialize expansion of tool_name.rs, preserving both field names,
// declaration order, and the absence of skip_serializing_if on namespace.
pub fn (tool &ToolName) serialize_json() !string {
	name := serde_json.quote_string(&tool.name)
	if namespace := tool.namespace {
		return '{"name":${name},"namespace":${serde_json.quote_string(&namespace)}}'
	}
	return '{"name":${name},"namespace":null}'
}

// Serde 1.0.228's struct_.rs generated visitor checks known fields as it reads
// them, rejects duplicates, and consumes unknown values as IgnoredAny. Raw
// fields retain duplicates and allow ignored numbers beyond f64's range.
pub fn ToolName.deserialize_json(text &string) !ToolName {
	value := serde_json.raw_json_value(text)!
	if value.text.starts_with('[') {
		sequence := value.sequence_values()!
		if sequence.len == 0 {
			return error('invalid length 0, expected struct ToolName with 2 elements')
		}
		name := sequence[0].string_owned()!
		// Unlike a missing map key, a missing sequence element has no implicit
		// Option default: namespace has no #[serde(default)] in the source.
		if sequence.len == 1 {
			return error('invalid length 1, expected struct ToolName with 2 elements')
		}
		mut namespace := ?string(none)
		if sequence[1].text != 'null' { namespace = sequence[1].string_owned()! }
		if sequence.len > 2 { return error('trailing characters') }
		return ToolName{ name: name, namespace: namespace }
	}
	fields := value.object_fields()!
	mut name := ''
	mut name_seen := false
	mut namespace := ?string(none)
	mut namespace_seen := false
	for index in 0 .. fields.len {
		field := &fields[index]
		match field.name {
			'name' {
				if name_seen { return error('duplicate field `name`') }
				name = field.value.string_owned()!
				name_seen = true
			}
			'namespace' {
				if namespace_seen { return error('duplicate field `namespace`') }
				if field.value.text != 'null' { namespace = field.value.string_owned()! }
				namespace_seen = true
			}
			else {}
		}
	}
	if !name_seen { return error('missing field `name`') }
	return ToolName{ name: name, namespace: namespace }
}
