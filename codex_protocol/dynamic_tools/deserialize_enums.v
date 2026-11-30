module dynamic_tools

import serde_json
import std_iter

pub fn DynamicToolSpec.deserialize_json(text &string) !DynamicToolSpec {
	return dynamic_tool_spec_from_field(raw_input(text)!)
}

pub fn DynamicToolSpec.from_value(value serde_json.Value) !DynamicToolSpec {
	return dynamic_tool_spec_from_field(FieldValue(value))
}

fn dynamic_tool_spec_from_field(value FieldValue) !DynamicToolSpec {
	name := 'internally tagged enum DynamicToolSpec'
	tagged := tagged_input(value, &name)!
	return match tagged.tag {
		'function' {
			DynamicToolSpec{ kind: .function, function: dynamic_tool_function_from_input(tagged.input)! }
		}
		'namespace' {
			DynamicToolSpec{ kind: .namespace, namespace: dynamic_tool_namespace_from_input(tagged.input)! }
		}
		else { return error('unknown variant `${tagged.tag}`, expected `function` or `namespace`') }
	}
}

pub fn DynamicToolNamespaceTool.deserialize_json(text &string) !DynamicToolNamespaceTool {
	return dynamic_tool_namespace_tool_from_field(raw_input(text)!)
}

pub fn DynamicToolNamespaceTool.from_value(value serde_json.Value) !DynamicToolNamespaceTool {
	return dynamic_tool_namespace_tool_from_field(FieldValue(value))
}

fn dynamic_tool_namespace_tool_from_field(value FieldValue) !DynamicToolNamespaceTool {
	name := 'internally tagged enum DynamicToolNamespaceTool'
	tagged := tagged_input(value, &name)!
	if tagged.tag != 'function' {
		return error('unknown variant `${tagged.tag}`, expected `function`')
	}
	return DynamicToolNamespaceTool{ function: dynamic_tool_function_from_input(tagged.input)! }
}

fn field_namespace_tools(value FieldValue) ![]DynamicToolNamespaceTool {
	mut tools := []DynamicToolNamespaceTool{}
	mut iter := std_iter.owned_array(field_sequence(value)!).into_iter()
	for {
		item := iter.next() or { break }
		tools << dynamic_tool_namespace_tool_from_field(item)!
	}
	return tools
}

fn field_content_items(value FieldValue) ![]DynamicToolCallOutputContentItem {
	mut items := []DynamicToolCallOutputContentItem{}
	mut iter := std_iter.owned_array(field_sequence(value)!).into_iter()
	for {
		item := iter.next() or { break }
		items << output_content_from_field(item)!
	}
	return items
}

pub fn DynamicToolCallOutputContentItem.from_value(value serde_json.Value) !DynamicToolCallOutputContentItem {
	return output_content_from_field(FieldValue(value))
}

fn output_content_from_field(value FieldValue) !DynamicToolCallOutputContentItem {
	name := 'internally tagged enum DynamicToolCallOutputContentItem'
	tagged := tagged_input(value, &name)!
	kind := match tagged.tag {
		'inputText' { DynamicToolCallOutputContentItemKind.input_text }
		'inputImage' { DynamicToolCallOutputContentItemKind.input_image }
		'inputAudio' { DynamicToolCallOutputContentItemKind.input_audio }
		else {
			return error('unknown variant `${tagged.tag}`, expected one of `inputText`, `inputImage`, `inputAudio`')
		}
	}
	payload_name := match kind {
		.input_text { 'text' }
		.input_image { 'imageUrl' }
		.input_audio { 'audioUrl' }
	}
	mut payload := ''
	mut seen := false
	if tagged.input.is_sequence {
		mut iter := std_iter.owned_array(tagged.input.sequence).into_iter()
		variant_name := match kind {
			.input_text { 'InputText' }
			.input_image { 'InputImage' }
			.input_audio { 'InputAudio' }
		}
		item := iter.next() or {
			return error('invalid length 0, expected struct variant DynamicToolCallOutputContentItem::${variant_name} with 1 element')
		}
		payload = field_string(item)!
		seen = true
		if _ := iter.next() { return error('trailing characters') }
	} else {
		mut iter := std_iter.owned_array(tagged.input.fields).into_iter()
		for {
			field := iter.next() or { break }
			if field.name == payload_name {
				if seen { return error('duplicate field `${payload_name}`') }
				payload = field_string(field.value)!
				seen = true
			}
		}
	}
	if !seen { return error('missing field `${payload_name}`') }
	return match kind {
		.input_text { DynamicToolCallOutputContentItem{ kind: kind, text: payload } }
		.input_image { DynamicToolCallOutputContentItem{ kind: kind, image_url: payload } }
		.input_audio { DynamicToolCallOutputContentItem{ kind: kind, audio_url: payload } }
	}
}
