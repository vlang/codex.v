module user_input

import codex_protocol.models
import json2
import std_ops
import std_path

// user_input.rs has no source tests. These are executable mapping regressions
// for its methods and the pinned Serde derives, including ownership-only risks.
fn test_user_input_wire_variants_and_field_order() {
	inputs := [
		UserInput.from_variant(UserInputText{ text: 'é\n"', text_elements: [TextElement.new(ByteRange{ start: 0, end: 2 }, none)] }),
		UserInput.from_variant(UserInputImage{ image_url: 'data:image/png;base64,AA', detail: .original }),
		UserInput.from_variant(UserInputLocalImage{ path: std_path.PathBuf.from('images/é.png'), detail: .low }),
		UserInput.from_variant(UserInputAudio{ audio_url: 'data:audio/wav;base64,AA' }),
		UserInput.from_variant(UserInputLocalAudio{ path: std_path.PathBuf.from('audio.wav') }),
		UserInput.from_variant(UserInputSkill{ name: 'skill', path: std_path.PathBuf.from('skills/SKILL.md') }),
		UserInput.from_variant(UserInputMention{ name: 'app', path: 'app://connector' }),
	]
	expected := [
		'{"type":"text","text":"é\\n\\\"","text_elements":[{"byte_range":{"start":0,"end":2},"placeholder":null}]}',
		'{"type":"image","image_url":"data:image/png;base64,AA","detail":"original"}',
		'{"type":"local_image","path":"images/é.png","detail":"low"}',
		'{"type":"audio","audio_url":"data:audio/wav;base64,AA"}',
		'{"type":"local_audio","path":"audio.wav"}',
		'{"type":"skill","name":"skill","path":"skills/SKILL.md"}',
		'{"type":"mention","name":"app","path":"app://connector"}',
	]
	for index in 0 .. inputs.len {
		input := &inputs[index]
		assert input.serialize_json() or { panic(err) } == expected[index]
		assert json2.encode(input) == expected[index]
		decoded := UserInput.deserialize_json(&expected[index]) or { panic(err) }
		assert input.equals(&decoded)
		copied := input.clone()
		assert input.equals(&copied)
		assert input.serialize_json() or { panic(err) } == expected[index]
	}
	assert json2.encode(&inputs) == '[' + expected.join(',') + ']'
}

fn test_user_input_serde_defaults_and_sequences() {
	fixtures := [
		'{"type":"text","text":"hello"}',
		'["text","hello"]',
		'["text","hello",[]]',
		'{"type":"text","text":"hello","other":{"ignored":true}}',
	]
	for index in 0 .. fixtures.len {
		input := UserInput.deserialize_json(&fixtures[index]) or { panic(err) }
		assert input.serialize_json() or { panic(err) } == '{"type":"text","text":"hello","text_elements":[]}'
	}
	for variant in ['image', 'local_image'] {
		field := if variant == 'image' { 'image_url' } else { 'path' }
		for detail in ['', ',"detail":null'] {
			wire := '{"type":"${variant}","${field}":"x"${detail}}'
			input := UserInput.deserialize_json(&wire) or { panic(err) }
			assert input.serialize_json() or { panic(err) } == '{"type":"${variant}","${field}":"x"}'
		}
		for detail in ['auto', 'low', 'high', 'original'] {
			wire := '["${variant}","x",{"${detail}":null}]'
			input := UserInput.deserialize_json(&wire) or { panic(err) }
			assert input.serialize_json() or { panic(err) } == '{"type":"${variant}","${field}":"x","detail":"${detail}"}'
		}
	}
	for wire in ['["audio","x"]', '["local_audio","x"]', '["skill","s","p"]', '["mention","s","p"]'] {
		input := UserInput.deserialize_json(&wire) or { panic(err) }
		encoded := input.serialize_json() or { panic(err) }
		roundtrip := UserInput.deserialize_json(&encoded) or { panic(err) }
		assert input.equals(&roundtrip)
	}
}

fn test_user_input_serde_rejects_invalid_fields_and_preserves_visitor_order() {
	invalid := [
		'{}',
		'[]',
		'null',
		'0',
		'"text"',
		'{"type":0}',
		'{"type":"Text"}',
		'{"type":"audio","audio_url":null}',
		'{"type":"audio"}',
		'{"type":"text","text":"x","text_elements":null}',
		'{"type":"text","text":"x","text_elements":[] ,"text_elements":[]}',
		'{"type":"text","text":"x","text":"x"}',
		'{"type":"image","image_url":"x","detail":null,"detail":null}',
		'{"type":"local_image","path":[]}',
		'{"type":"skill","name":"x"}',
		'{"type":"mention","name":"x","path":"a","path":"b"}',
		'["text"]',
		'["text","x",[],null]',
		'["audio","x",null]',
		'["skill","s"]',
		'["mention","s",null]',
	]
	for index in 0 .. invalid.len {
		if result := UserInput.deserialize_json(&invalid[index]) {
			assert false, 'unexpected success: ${result.serialize_json() or { panic(err) }}'
		}
	}
	// Arbitrary-precision numbers are buffered as Number maps, including huge
	// values in unknown fields. They do not fail the Content buffering pass.
	large_unknown := '{"type":"audio","audio_url":"x","unknown":1e999}'
	decoded_large_unknown := UserInput.deserialize_json(&large_unknown) or { panic(err) }
	assert decoded_large_unknown.serialize_json() or { panic(err) } == '{"type":"audio","audio_url":"x"}'
	buffer_first := '{"text":null,"type":"text","unknown":1e999}'
	if _ := UserInput.deserialize_json(&buffer_first) {
		assert false
	} else {
		assert err.msg() == 'invalid type: null, expected a string'
	}
	tag_first := '{"type":"unknown","unknown":1e999}'
	if _ := UserInput.deserialize_json(&tag_first) {
		assert false
	} else {
		assert err.msg().starts_with('unknown variant `unknown`')
	}
	duplicate_tag := '{"type":"text","type":null,"text":"x"}'
	if _ := UserInput.deserialize_json(&duplicate_tag) {
		assert false
	} else {
		assert err.msg() == 'duplicate field `type`'
	}
	duplicate_text := '{"type":"text","text":"x","text":null}'
	if _ := UserInput.deserialize_json(&duplicate_text) {
		assert false
	} else {
		assert err.msg() == 'duplicate field `text`'
	}
	// An inactive variant's field is an unknown field, including duplicates.
	inactive := '{"type":"audio","audio_url":"x","text":null,"text":false,"detail":0}'
	decoded_inactive := UserInput.deserialize_json(&inactive) or { panic(err) }
	assert decoded_inactive.variant is UserInputAudio
}

fn test_byte_range_and_text_element_serde() {
	range := ByteRange.from_range(std_ops.Range[uint]{ start: 8, end: 2 })
	assert range == ByteRange{ start: 8, end: 2 }
	assert range.clone() == range
	for wire in ['{"start":8,"end":2}', '[8,2]', '{"end":2,"start":8,"unknown":1e999}'] {
		assert ByteRange.deserialize_json(&wire) or { panic(err) } == range
	}
	maximum := '{"start":${~uint(0)},"end":${~uint(0)}}'
	assert ByteRange.deserialize_json(&maximum) or { panic(err) } == ByteRange{ start: ~uint(0), end: ~uint(0) }
	for wire in ['{"start":-1,"end":0}', '{"start":-0,"end":0}', '{"start":1.0,"end":2}',
		'{"start":1e0,"end":2}', '{"start":18446744073709551616,"end":0}', '{"start":0}', '{"end":0}',
		'{"start":0,"end":0,"start":null}', '[0]', '[0,1,2]'] {
		if _ := ByteRange.deserialize_json(&wire) {
			assert false, wire
		}
	}
	negative := '{"start":-1,"end":0}'
	if _ := ByteRange.deserialize_json(&negative) {
		assert false
	} else {
		assert err.msg() == 'invalid value: integer `-1`, expected usize at line 1 column 2'
	}
	negative_zero := '{"start":-0,"end":0}'
	if _ := ByteRange.deserialize_json(&negative_zero) {
		assert false
	} else {
		assert err.msg() == 'invalid type: floating point `-0.0`, expected usize at line 1 column 2'
	}
	for wire in ['{"byte_range":{"start":8,"end":2}}', '{"byte_range":[8,2],"placeholder":null}',
		'[[8,2],null]'] {
		element := TextElement.deserialize_json(&wire) or { panic(err) }
		assert element == TextElement.new(range, none)
		assert element.serialize_json() or { panic(err) } == '{"byte_range":{"start":8,"end":2},"placeholder":null}'
	}
	for wire in ['[[0,1]]', '{"placeholder":"x"}', '{"byte_range":[0,1],"placeholder":0}',
		'{"byte_range":[0,1],"placeholder":null,"placeholder":null}',
		'{"byte_range":[0,1],"byte_range":null}'] {
		if _ := TextElement.deserialize_json(&wire) {
			assert false, wire
		}
	}
	element := TextElement.new(ByteRange{ start: 1, end: 2 }, '')
	assert json2.encode(&element) == '{"byte_range":{"start":1,"end":2},"placeholder":""}'
}

fn test_placeholder_uses_utf8_byte_boundaries_and_stored_precedence() {
	text := 'Aé🦀Z'
	for range in [ByteRange{ start: 2, end: 3 }, ByteRange{ start: 1, end: 2 },
		ByteRange{ start: 4, end: 7 }, ByteRange{ start: 7, end: 4 }, ByteRange{ start: 0, end: 9 },
		ByteRange{ start: ~uint(0), end: ~uint(0) }] {
		element := TextElement.new(range, none)
		assert !element.placeholder(&text).has_value
	}
	for range in [ByteRange{ start: 0, end: 0 }, ByteRange{ start: 1, end: 1 },
		ByteRange{ start: 3, end: 3 }, ByteRange{ start: 8, end: 8 }] {
		element := TextElement.new(range, none)
		assert element.placeholder(&text).to_owned() == ?string('')
	}
	element := TextElement.new(ByteRange{ start: 1, end: 7 }, none)
	assert element.placeholder(&text).to_owned() == ?string('é🦀')
	prefix := 'é'
	crab := '🦀'
	assert element.placeholder(&text).strip_prefix(&prefix).equals(&crab)
	assert !element.placeholder(&text).strip_prefix(&crab).has_value
	assert !element.not_hidden_placeholder_for_conversion_only().has_value
	mut stored := TextElement.new(ByteRange{ start: ~uint(0), end: 0 }, 'stored')
	assert stored.placeholder(&text).to_owned() == ?string('stored')
	stored.set_placeholder('')
	assert stored.placeholder(&text).to_owned() == ?string('')
	stored.set_placeholder(none)
	assert !stored.placeholder(&text).has_value
}

// serde_json's arbitrary_precision deserialize_any preserves signed integer
// -0 as I64(0). The internally tagged enum sees that Content rather than the
// Float(-0.0) that a direct typed usize deserializer receives.
fn test_buffered_byte_ranges_preserve_integer_visitors_and_negative_zero() ! {
	for wire in [
		'{"type":"text","text":"x","text_elements":[{"byte_range":{"start":-0,"end":-0},"placeholder":null}]}',
		'["text","x",[[[-0,-0],null]]]',
	] {
		input := UserInput.deserialize_json(&wire)!
		assert input.serialize_json()! == '{"type":"text","text":"x","text_elements":[{"byte_range":{"start":0,"end":0},"placeholder":null}]}'
	}
	maximum := '{"type":"text","text":"x","text_elements":[{"byte_range":{"start":${~uint(0)},"end":${~uint(0)}}}]}'
	input := UserInput.deserialize_json(&maximum)!
	assert input.serialize_json()! == '{"type":"text","text":"x","text_elements":[{"byte_range":{"start":${~uint(0)},"end":${~uint(0)}},"placeholder":null}]}'
	for value in ['-1', '-9223372036854775808'] {
		wire := '{"type":"text","text":"x","text_elements":[{"byte_range":{"start":${value},"end":0}}]}'
		if _ := UserInput.deserialize_json(&wire) {
			assert false
		} else {
			assert err.msg() == 'invalid value: integer `${value}`, expected usize'
		}
	}
	// TextElement and ByteRange direct entries retain the typed numeric path.
	direct := '{"byte_range":{"start":-0,"end":0}}'
	if _ := TextElement.deserialize_json(&direct) {
		assert false
	} else {
		assert err.msg() == 'invalid type: floating point `-0.0`, expected usize at line 1 column 2'
	}
}

fn test_buffered_byte_ranges_reject_arbitrary_precision_number_maps() {
	for value in ['1.0', '1e0', '-0.0', '-0e0', '1e999', '18446744073709551616', '-9223372036854775809'] {
		// Exercise both fields in both map and sequence representations.
		for range in ['{"start":${value},"end":0}', '{"start":0,"end":${value}}', '[${value},0]',
			'[0,${value}]'] {
			wire := '{"type":"text","text":"x","text_elements":[{"byte_range":${range}}]}'
			if _ := UserInput.deserialize_json(&wire) {
				assert false, wire
			} else {
				assert err.msg() == 'invalid type: map, expected usize'
			}
		}
	}
	for value in ['null', 'false', '"0"', '[]', '{}'] {
		wire := '{"type":"text","text":"x","text_elements":[{"byte_range":{"start":${value},"end":0}}]}'
		if _ := UserInput.deserialize_json(&wire) {
			assert false, wire
		} else {
			assert err.msg().ends_with(', expected usize')
		}
	}
}

fn test_user_input_partial_eq_delegates_path_equality() {
	left := UserInput.from_variant(UserInputLocalImage{ path: std_path.PathBuf.from('a//./b/'), detail: models.ImageDetail.high })
	right := UserInput.from_variant(UserInputLocalImage{ path: std_path.PathBuf.from('a/b'), detail: .high })
	assert left.equals(&right)
	assert left == right
	other_detail := UserInput.from_variant(UserInputLocalImage{ path: std_path.PathBuf.from('a/b'), detail: .low })
	assert !left.equals(&other_detail)
	mention_left := UserInput.from_variant(UserInputMention{ name: 'x', path: 'a//b' })
	mention_right := UserInput.from_variant(UserInputMention{ name: 'x', path: 'a/b' })
	assert !mention_left.equals(&mention_right)
	assert mention_left != mention_right
	assert !left.equals(&mention_left)
}

fn test_native_path_serialization_errors_propagate() {
	$if !windows {
		path := std_path.PathBuf.from([u8(0xff)].bytestr())
		input := UserInput.from_variant(UserInputLocalImage{ path: path })
		if _ := input.serialize_json() {
			assert false
		} else {
			assert err.msg() == 'path contains invalid UTF-8 characters'
		}
	}
}

fn test_json_input_requires_rust_string_utf8_before_visiting_fields() {
	invalid := [u8(0xff)].bytestr()
	for text in ['{"type":"text","text":"${invalid}"}',
		'{"type":"text","text":"ok","unknown":"${invalid}"}',
		'{"${invalid}":null,"type":"text","text":"ok"}', '{"type":"${invalid}","text":"ok"}'] {
		if _ := UserInput.deserialize_json(&text) {
			assert false, 'invalid UTF-8 user input accepted'
		} else {
			assert err.msg() == 'invalid unicode code point'
		}
	}
	for text in ['{"byte_range":[0,1],"placeholder":"${invalid}"}',
		'{"byte_range":[0,1],"unknown":"${invalid}"}', '{"byte_range":[0,1],"${invalid}":null}'] {
		if _ := TextElement.deserialize_json(&text) {
			assert false, 'invalid UTF-8 text element accepted'
		} else {
			assert err.msg() == 'invalid unicode code point'
		}
	}
	for text in ['{"start":0,"end":1,"unknown":"${invalid}"}', '{"start":0,"end":1,"${invalid}":null}'] {
		if _ := ByteRange.deserialize_json(&text) {
			assert false, 'invalid UTF-8 byte range input accepted'
		} else {
			assert err.msg() == 'invalid unicode code point'
		}
	}
}
