module thread_id

import json2
import math.unsigned

fn owned(text string) string {
	$if ownership ? {
		return text.to_owned()
	}
	return text.clone()
}

struct NestedThread {
	id ThreadId
}

// V mapping checks supplement the unchanged source test. The caller's owned
// text survives parsing, while identifier copies contain no allocated strings.
fn test_copy_identifiers_and_codecs_preserve_borrowed_owners() {
	text := owned('123E4567-E89B-12D3-A456-426614174000')
	id := ThreadId.from_string(&text) or { panic(err) }
	copy := id
	for _ in 0 .. 2 {
		assert ThreadId.try_from_str(&text) or { panic(err) } == id
		assert id.str() == '123e4567-e89b-12d3-a456-426614174000'
		assert id.into_string() == copy.str()
		assert id.clone() == copy
		encoded := id.serialize_json() or { panic(err) }
		assert encoded == '"123e4567-e89b-12d3-a456-426614174000"'
		assert ThreadId.deserialize_json(&encoded) or { panic(err) } == copy
		assert json2.encode(NestedThread{ id: copy }) == '{"id":${encoded}}'
	}
	assert text == '123E4567-E89B-12D3-A456-426614174000'
	assert ThreadId.try_from_string(text.clone()) or { panic(err) } == id
	assert ThreadId.from_u128(unsigned.Uint128{
		hi: 0x123e4567e89b12d3
		lo: 0xa456426614174000
	}) == id
	rollout := RolloutId(id)
	assert rollout.uuid == id.uuid
	assert '${rollout}' == id.str()
}

fn test_identifier_deserialization_rejects_non_strings_and_invalid_uuid_text() {
	for encoded in ['null', 'true', '7', '[]', '{}', '""', '"thread-id"',
		'" 123e4567-e89b-12d3-a456-426614174000"', '"123e4567-e89b-12d3-a456-426614174000 "'] {
		if _ := ThreadId.deserialize_json(&encoded) {
			assert false, encoded
		}
	}
	invalid_utf8 := '"' + [u8(0xff)].bytestr() + '"'
	if _ := ThreadId.deserialize_json(&invalid_utf8) {
		assert false
	} else {
		assert err.msg() == 'invalid unicode code point at line 1 column 3'
	}
}
