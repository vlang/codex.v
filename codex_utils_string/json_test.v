module codex_utils_string

import json2
import serde_json
import std_io
import strings

struct TestPayload {}

// Explicit equivalent of the source's custom Serialize implementation.
fn (value &TestPayload) serialize_json() !string {
	workspaces := {
		'/tmp/東京': TestWorkspace{}
	}
	mut out := '{"workspaces":{'
	mut keys := workspaces.keys()
	keys.sort()
	for index, key in keys {
		if index > 0 {
			out += ','
		}
		out += serde_json.quote_string(&key)
		out += ':'
		workspace := workspaces[key] or { return error('missing workspace') }
		out += serde_json.to_string(&workspace)!
	}
	return out + '}}'
}

struct TestWorkspace {}

// Explicit equivalent of the source's custom Serialize implementation.
fn (value &TestWorkspace) serialize_json() !string {
	label := 'Agentlarım'
	emoji := '🚀'
	return '{"label":' + serde_json.quote_string(&label) + ',"emoji":' +
		serde_json.quote_string(&emoji) + '}'
}

struct ParsedPayload {
	workspaces map[string]ParsedWorkspace
}

struct ParsedWorkspace {
	label string
	emoji string
}

fn test_to_ascii_json_string_escapes_non_ascii_strings() ! {
	value := TestPayload{}
	expected_value := ParsedPayload{
		workspaces: {
			'/tmp/東京': ParsedWorkspace{
				label: 'Agentlarım'
				emoji: '🚀'
			}
		}
	}
	serialized := to_ascii_json_string(&value)!
	assert serialized == r'{"workspaces":{"/tmp/\u6771\u4eac":{"label":"Agentlar\u0131m","emoji":"\ud83d\ude80"}}}'
	for ch in serialized {
		assert ch < 128
	}
	assert !serialized.contains('東京')
	assert !serialized.contains('Agentlarım')
	assert !serialized.contains('🚀')
	parsed := json2.decode[ParsedPayload](serialized)!
	assert parsed == expected_value
}

struct StringPayload {
	value string
}

fn (value &StringPayload) serialize_json() !string {
	return serde_json.quote_string(&value.value)
}

struct FailingPayload {}

fn (value &FailingPayload) serialize_json() !string {
	return error('serializer failed')
}

fn test_ascii_json_keeps_existing_ascii_escapes_and_propagates_serialization_errors() ! {
	value := StringPayload{ value: '"\\\n\té🚀' }
	output := to_ascii_json_string(&value)!
	assert output == r'"\"\\\n\t\u00e9\ud83d\ude80"'
	failure := FailingPayload{}
	if _ := to_ascii_json_string(&failure) {
		assert false, 'expected serializer error'
	} else {
		assert err.msg() == 'serializer failed'
	}
}

struct ShortWriter {
mut:
	output strings.Builder
}

fn (mut writer ShortWriter) write(bytes []u8) !int {
	if bytes.len == 0 {
		return 0
	}
	writer.output.write_u8(bytes[0])
	return 1
}

struct FailedWriter {}

fn (mut writer FailedWriter) write(bytes []u8) !int {
	return error('writer failed')
}

struct ZeroWriter {}

fn (mut writer ZeroWriter) write(bytes []u8) !int {
	return 0
}

fn test_ascii_formatter_handles_short_writes_and_writer_errors() ! {
	fragment := 'aé🚀z'
	mut formatter := AsciiJsonFormatter{}
	mut writer := ShortWriter{ output: strings.new_builder(0) }
	formatter.write_string_fragment(mut writer, &fragment)!
	assert writer.output.str() == r'a\u00e9\ud83d\ude80z'
	mut failed := FailedWriter{}
	formatter.write_string_fragment(mut failed, &fragment) or {
		assert err.msg() == 'writer failed'
		mut zero := ZeroWriter{}
		formatter.write_string_fragment(mut zero, &fragment) or {
			assert err.msg() == 'failed to write whole buffer'
			return
		}
		assert false, 'zero write must fail'
		return
	}
	assert false, 'writer error must propagate'
}

struct InterruptedWriter {
mut:
	output         strings.Builder
	interrupt_next bool = true
}

fn (mut writer InterruptedWriter) write(bytes []u8) !int {
	if writer.interrupt_next {
		writer.interrupt_next = false
		return std_io.Error.new(.interrupted, 'write interrupted')
	}
	writer.output.write_u8(bytes[0])
	writer.interrupt_next = true
	return 1
}

fn test_ascii_formatter_retries_interruptions_without_losing_partial_writes() ! {
	fragment := 'aé🚀z'
	mut formatter := AsciiJsonFormatter{}
	mut writer := InterruptedWriter{ output: strings.new_builder(0) }
	formatter.write_string_fragment(mut writer, &fragment)!
	assert writer.output.str() == r'a\u00e9\ud83d\ude80z'
}

fn test_ascii_serialization_borrows_heap_payload() ! {
	$if ownership ? {
		payload := StringPayload{ value: 'hello 東京 🚀'.to_owned() }
		first := to_ascii_json_string(&payload)!
		assert to_ascii_json_string(&payload)! == first
		assert payload.value == 'hello 東京 🚀'
		assert first == r'"hello \u6771\u4eac \ud83d\ude80"'
	}
}
