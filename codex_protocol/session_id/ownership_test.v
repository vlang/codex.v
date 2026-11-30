module session_id

import codex_protocol.thread_id
import json2
import uuid

fn owned(text string) string {
	$if ownership ? {
		return text.to_owned()
	}
	return text.clone()
}

struct RecordedHash {
mut:
	bytes []u8
}

fn (mut state RecordedHash) write(bytes &[]u8) {
	for byte in *bytes { state.bytes << byte }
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

fn (mut formatter RecordedFormatter) debug_struct_field1_finish(type_name &string, field_name &string, value uuid.Uuid) ! {
	if formatter.fail { return error('formatter failed') }
	formatter.fields << type_name.clone()
	formatter.fields << field_name.clone()
	formatter.fields << value.str()
}

struct NestedSession {
	id SessionId
}

fn test_copy_conversions_serde_and_traits_retain_the_source_uuid() {
	text := owned('123e4567-e89b-12d3-a456-426614174000')
	id := SessionId.from_string(&text) or { panic(err) }
	thread_value := id.into_thread_id()
	for _ in 0 .. 2 {
		assert SessionId.try_from_str(&text) or { panic(err) } == id
		assert thread_id.ThreadId.from_string(&text) or { panic(err) } == thread_value
		assert SessionId.from_thread_id(thread_value) == id
		assert id.into_string() == text
		assert id.clone() == id
		encoded := id.serialize_json() or { panic(err) }
		assert encoded == '"${text}"'
		assert SessionId.deserialize_json(&encoded) or { panic(err) } == id
		assert json2.encode(NestedSession{ id: id }) == '{"id":${encoded}}'
		mut session_hash := RecordedHash{}
		mut thread_hash := RecordedHash{}
		id.hash(mut session_hash)
		thread_value.hash(mut thread_hash)
		assert session_hash.bytes == [u8(0x12), 0x3e, 0x45, 0x67, 0xe8, 0x9b, 0x12, 0xd3, 0xa4,
			0x56, 0x42, 0x66, 0x14, 0x17, 0x40, 0x00]
		assert session_hash.bytes == thread_hash.bytes
		mut formatter := RecordedFormatter{}
		id.debug_fmt(mut formatter) or { panic(err) }
		thread_value.debug_fmt(mut formatter) or { panic(err) }
		id.display_fmt(mut formatter) or { panic(err) }
		thread_value.display_fmt(mut formatter) or { panic(err) }
		assert formatter.fields == ['SessionId', 'uuid', text.clone(), 'ThreadId', 'uuid',
			text.clone(), text.clone(), text.clone()]
	}
	assert SessionId.try_from_string(text.clone()) or { panic(err) } == id
	assert text == '123e4567-e89b-12d3-a456-426614174000'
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
	if _ := thread_value.display_fmt(mut failing) {
		assert false
	} else {
		assert err.msg() == 'formatter failed'
	}
	if _ := thread_value.debug_fmt(mut failing) {
		assert false
	} else {
		assert err.msg() == 'formatter failed'
	}
}

fn test_session_decoder_retains_uuid_validation() {
	for encoded in ['null', 'true', '7', '[]', '{}', '"legacy-id"'] {
		if _ := SessionId.deserialize_json(&encoded) {
			assert false, encoded
		}
	}
	invalid_utf8 := '"' + [u8(0xff)].bytestr() + '"'
	if _ := SessionId.deserialize_json(&invalid_utf8) {
		assert false
	} else {
		assert err.msg() == 'invalid unicode code point at line 1 column 3'
	}
}
