module codex_utils_redacted_string

import json2

// lib.rs has no source tests. These checks verify the explicit V ownership,
// Debug and transparent-Serde mappings of its methods and derived traits.
struct RecordedDebug {
mut:
	writes []string
	fail   bool
}

fn (mut formatter RecordedDebug) write_str(text &string) ! {
	if formatter.fail { return error('formatter failed') }
	formatter.writes << text.clone()
}

struct Envelope {
	secret RedactedString
}

fn owned(text string) string {
	$if ownership ? {
		return text.to_owned()
	}
	return text.clone()
}

fn test_borrowed_string_and_debug_traits_retain_the_owner() {
	text := owned('private credential')
	value := RedactedString.from_str(&text)
	cloned := value.clone()
	for _ in 0 .. 2 {
		assert *value.deref() == 'private credential'
		assert value == cloned
		assert value.str() == '<redacted>'
		assert '${value}' == '<redacted>'
		assert value.serialize_json() or { panic(err) } == '"private credential"'
		mut formatter := RecordedDebug{}
		value.debug_fmt(mut formatter) or { panic(err) }
		assert formatter.writes == ['<redacted>']
	}
	assert text == 'private credential'
	assert *value.deref() == text
	inner := cloned.into_inner()
	assert inner == text
	mut failing := RecordedDebug{ fail: true }
	value.debug_fmt(mut failing) or {
		assert err.msg() == 'formatter failed'
		assert *value.deref() == text
		return
	}
	assert false
}

fn test_mutable_dereference_and_consuming_inner_preserve_string_storage() {
	mut value := RedactedString.from_string(owned('secret'))
	independent := value.clone()
	{
		mut inner := value.deref_mut()
		// V's pointer-write syntax requires unsafe; the reference remains within
		// the owner's lifetime and its exclusive mutable-borrow scope here.
		unsafe { *inner += ' changed' }
	}
	assert *value.deref() == 'secret changed'
	assert *independent.deref() == 'secret'
	assert value != independent
	changed_inner := value.into_inner()
	cloned_inner := independent.into_inner()
	default_inner := RedactedString{}.into_inner()
	assert changed_inner == 'secret changed'
	assert cloned_inner == 'secret'
	assert default_inner == ''
}

fn test_transparent_serde_and_nested_debug_use_distinct_source_traits() {
	text := owned('"line\\n雪\\\""')
	value := RedactedString.deserialize_json(&text) or { panic(err) }
	assert *value.deref() == 'line\n雪"'
	assert value.serialize_json() or { panic(err) } == text
	assert json2.encode(Envelope{ secret: value.clone() }) == '{"secret":${text}}'
	debug := '${Envelope{ secret: value.clone() }}'
	assert debug.contains('<redacted>')
	assert !debug.contains('雪')
	assert *value.deref() == 'line\n雪"'
	assert text == '"line\\n雪\\\""'
}

fn test_transparent_deserialize_rejects_non_strings_and_invalid_strings() {
	for encoded in ['null', 'false', '123', '[]', '{}', '{"value":"secret"}', '"\\ud800"',
		'"x" trailing'] {
		if _ := RedactedString.deserialize_json(&encoded) {
			assert false, encoded
		}
	}
}
