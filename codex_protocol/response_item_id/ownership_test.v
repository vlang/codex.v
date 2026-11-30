module response_item_id

import json2

fn owned(text string) string {
	$if ownership ? {
		return text.to_owned()
	}
	return text.clone()
}

struct RecordedHash {
mut:
	fields []string
}

fn (mut state RecordedHash) write_str(value &string) {
	state.fields << value.clone()
}

struct RecordedFormatter {
mut:
	fields []string
	fail   bool
}

fn (mut formatter RecordedFormatter) write_str(value &string) ! {
	if formatter.fail { return error('formatter failed') }
	formatter.fields << value.clone()
}

fn (mut formatter RecordedFormatter) debug_tuple_field1_finish(type_name &string, value &string) ! {
	if formatter.fail { return error('formatter failed') }
	formatter.fields << type_name.clone()
	formatter.fields << value.clone()
}

struct NestedResponseItem {
	id ResponseItemId
}

fn test_borrowed_prefix_suffix_and_id_operations_retain_owners() {
	prefix := owned('msg')
	suffix := owned('test')
	id := ResponseItemId.with_suffix(&prefix, &suffix)
	copy := id.clone()
	later := ResponseItemId.from_server(owned('msg_z'))
	for _ in 0 .. 2 {
		assert *id.as_ref() == 'msg_test'
		assert *id.deref() == 'msg_test'
		assert id == copy
		assert id < later
		assert id.cmp(&copy) == 0
		assert id.cmp(&later) == -1
		assert later.partial_cmp(&id) or { panic('missing comparison') } == 1
		encoded := id.serialize_json() or { panic(err) }
		assert ResponseItemId.deserialize_json(&encoded) or { panic(err) } == copy
		assert json2.encode(NestedResponseItem{ id: id.clone() }) == '{"id":"msg_test"}'
		mut state := RecordedHash{}
		id.hash(mut state)
		assert state.fields == ['msg_test']
		mut formatter := RecordedFormatter{}
		id.debug_fmt(mut formatter) or { panic(err) }
		id.display_fmt(mut formatter) or { panic(err) }
		assert formatter.fields == ['ResponseItemId', 'msg_test', 'msg_test']
	}
	assert prefix == 'msg'
	assert suffix == 'test'
	assert id.clone().into_string() == 'msg_test'
	assert *id.as_str() == 'msg_test'
	mut failing := RecordedFormatter{ fail: true }
	if _ := id.display_fmt(mut failing) {
		assert false
	} else {
		assert err.msg() == 'formatter failed'
	}
	if _ := id.debug_fmt(mut failing) {
		assert false
	} else {
		assert err.msg() == 'formatter failed'
	}
}

fn test_transparent_decode_accepts_empty_and_escaped_strings_only() {
	for encoded in ['""', '"_"', '"msg_\\u00e9"', '"legacy\\nvalue"'] {
		id := ResponseItemId.deserialize_json(&encoded) or { panic(err) }
		wire := id.serialize_json() or { panic(err) }
		assert ResponseItemId.deserialize_json(&wire) or { panic(err) } == id
	}
	for encoded in ['null', 'false', '7', '[]', '{}', '{"value":"msg_test"}'] {
		if _ := ResponseItemId.deserialize_json(&encoded) {
			assert false, encoded
		}
	}
	invalid_utf8 := '"' + [u8(0xff)].bytestr() + '"'
	if _ := ResponseItemId.deserialize_json(&invalid_utf8) {
		assert false
	} else {
		assert err.msg() == 'invalid unicode code point at line 1 column 3'
	}
}

fn test_display_suffix_retains_nested_borrows_and_formats_their_values() {
	prefix := owned('msg')
	suffix := owned('test')
	suffix_ref := &suffix
	integer := 37
	boolean := true
	id := ResponseItemId.from_server(owned('other'))
	for _ in 0 .. 2 {
		assert ResponseItemId.with_suffix(&prefix, &suffix_ref).str() == 'msg_test'
		assert ResponseItemId.with_suffix(&prefix, &integer).str() == 'msg_37'
		assert ResponseItemId.with_suffix(&prefix, &boolean).str() == 'msg_true'
		assert ResponseItemId.with_suffix(&prefix, &id).str() == 'msg_other'
	}
	assert suffix == 'test'
	assert prefix == 'msg'
	assert id.str() == 'other'
}
