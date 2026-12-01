module parse_command

import serde_json
import std_path

// The Rust owner has no tests. These fixtures exercise its Serde-derived
// variants, attributes, and PathBuf dependency; they add no command parsing.
fn test_all_variants_preserve_source_field_order_tags_and_null_options() ! {
	fixtures := [
		'{"type":"read","cmd":"cat a","name":"a","path":"relative/a"}',
		'{"type":"list_files","cmd":"ls","path":null}',
		'{"type":"list_files","cmd":"ls /tmp","path":"/tmp"}',
		'{"type":"search","cmd":"rg x","query":"x","path":null}',
		'{"type":"search","cmd":"find","query":null,"path":"."}',
		'{"type":"unknown","cmd":"echo hi"}',
	]
	for index in 0 .. fixtures.len {
		command := ParsedCommand.deserialize_json(&fixtures[index])!
		assert command.serialize_json()! == fixtures[index]
		assert serde_json.to_string(&command)! == fixtures[index]
		assert command == command.clone()
	}
	read := ParsedCommand.deserialize_json(&fixtures[0])!
	assert read == ParsedCommand.from_variant(Read{ cmd: 'cat a', name: 'a', path: std_path.PathBuf.from('relative/a') })
}

fn test_missing_optional_fields_deserialize_as_none_but_are_serialized_null() ! {
	list := '{"cmd":"ls","type":"list_files"}'
	search := '{"query":null,"type":"search","cmd":"rg"}'
	assert ParsedCommand.deserialize_json(&list)!.serialize_json()! == '{"type":"list_files","cmd":"ls","path":null}'
	assert ParsedCommand.deserialize_json(&search)!.serialize_json()! == '{"type":"search","cmd":"rg","query":null,"path":null}'
	empty_strings := '{"type":"search","cmd":"","query":"","path":""}'
	assert ParsedCommand.deserialize_json(&empty_strings)!.serialize_json()! == empty_strings
}

fn test_internally_tagged_enum_supports_sequences_with_source_lengths() ! {
	sequences := [
		'["read","cat a","a","relative/a"]',
		'["list_files","ls",null]',
		'["search","rg x","x","."]',
		'["unknown","echo"]',
	]
	objects := [
		'{"type":"read","cmd":"cat a","name":"a","path":"relative/a"}',
		'{"type":"list_files","cmd":"ls","path":null}',
		'{"type":"search","cmd":"rg x","query":"x","path":"."}',
		'{"type":"unknown","cmd":"echo"}',
	]
	for index in 0 .. sequences.len {
		assert ParsedCommand.deserialize_json(&sequences[index])! == ParsedCommand.deserialize_json(&objects[index])!
	}
	errors := [
		['[]', 'missing field `type`'],
		['["read"]', 'invalid length 0, expected struct variant ParsedCommand::Read with 3 elements'],
		['["read","cat"]',
			'invalid length 1, expected struct variant ParsedCommand::Read with 3 elements'],
		['["read","cat","a"]',
			'invalid length 2, expected struct variant ParsedCommand::Read with 3 elements'],
		['["list_files","ls"]',
			'invalid length 1, expected struct variant ParsedCommand::ListFiles with 2 elements'],
		['["search","rg",null]',
			'invalid length 2, expected struct variant ParsedCommand::Search with 3 elements'],
		['["unknown"]',
			'invalid length 0, expected struct variant ParsedCommand::Unknown with 1 element'],
		['["unknown","echo",null]', 'invalid length 2, expected 1 element in sequence'],
	]
	for index in 0 .. errors.len { assert_command_error(&errors[index][0], &errors[index][1]) }
}

fn assert_command_error(text &string, expected &string) {
	if _ := ParsedCommand.deserialize_json(text) {
		assert false, *text
	} else {
		assert err.msg() == *expected, err.msg()
	}
}

fn test_tags_missing_fields_and_duplicate_errors_follow_source_visitors() {
	errors := [
		['{}', 'missing field `type`'],
		['{"type":"Read"}',
			'unknown variant `Read`, expected one of `read`, `list_files`, `search`, `unknown`'],
		['{"type":"listFiles"}',
			'unknown variant `listFiles`, expected one of `read`, `list_files`, `search`, `unknown`'],
		['{"type":0,"cmd":"cat"}', 'invalid type: integer `0`, expected variant identifier'],
		['{"type":-0}', 'invalid type: integer `0`, expected variant identifier'],
		['{"type":1.0}', 'invalid type: number, expected variant identifier'],
		['{"type":"unknown","type":"unknown","cmd":"x"}', 'duplicate field `type`'],
		['{"type":"read"}', 'missing field `cmd`'],
		['{"type":"read","cmd":"cat"}', 'missing field `name`'],
		['{"type":"read","cmd":"cat","name":"a"}', 'missing field `path`'],
		['{"type":"search","cmd":"a","cmd":"b"}', 'duplicate field `cmd`'],
		['{"type":"read","cmd":"cat","name":"a","name":"b","path":"a"}', 'duplicate field `name`'],
		['{"type":"list_files","cmd":"ls","path":null,"path":"."}', 'duplicate field `path`'],
		['{"type":"search","cmd":"rg","query":null,"query":"x"}', 'duplicate field `query`'],
	]
	for index in 0 .. errors.len { assert_command_error(&errors[index][0], &errors[index][1]) }
}

fn test_buffered_field_types_and_arbitrary_precision_number_maps() {
	errors := [
		['{"type":"unknown","cmd":null}', 'invalid type: null, expected a string'],
		['{"type":"unknown","cmd":-0}', 'invalid type: integer `0`, expected a string'],
		['{"type":"unknown","cmd":1.0}', 'invalid type: map, expected a string'],
		['{"type":"unknown","cmd":1e9999}', 'invalid type: map, expected a string'],
		['{"type":"unknown","cmd":18446744073709551616}', 'invalid type: map, expected a string'],
		['{"type":"read","cmd":"cat","name":"a","path":null}',
			'invalid type: null, expected path string'],
		['{"type":"read","cmd":"cat","name":"a","path":7}',
			'invalid type: integer `7`, expected path string'],
		['{"type":"search","cmd":"rg","query":true}', 'invalid type: boolean `true`, expected a string'],
		['0', 'invalid type: integer `0`, expected internally tagged enum ParsedCommand'],
		['-0', 'invalid type: integer `0`, expected internally tagged enum ParsedCommand'],
		['1.0', 'missing field `type`'],
		['1e9999', 'missing field `type`'],
	]
	for index in 0 .. errors.len { assert_command_error(&errors[index][0], &errors[index][1]) }
}

fn test_unknown_fields_are_buffered_as_content_before_variant_selection() ! {
	extra := '{"name":false,"query":[],"path":{},"path":null,"extra":1e9999,"type":"unknown","cmd":"x"}'
	assert ParsedCommand.deserialize_json(&extra)! == ParsedCommand.from_variant(Unknown{ cmd: 'x' })
	number_key := '{"type":"unknown","cmd":"x","extra":{"$serde_json::private::Number":false}}'
	assert ParsedCommand.deserialize_json(&number_key)! == ParsedCommand.from_variant(Unknown{ cmd: 'x' })
	invalid_surrogate := '{"extra":"\\uD800","type":"unknown","cmd":"x"}'
	surrogate_error := 'unexpected end of hex escape at line 1 column 8'
	assert_command_error(&invalid_surrogate, &surrogate_error)
	invalid_byte := [u8(255)].bytestr()
	invalid_unknown := '{"type":"unknown","cmd":"x","extra":"' + invalid_byte + '"}'
	invalid_known := '{"type":"unknown","cmd":"' + invalid_byte + '"}'
	unicode_error := 'invalid unicode code point at line 1 column 3'
	assert_command_error(&invalid_unknown, &unicode_error)
	assert_command_error(&invalid_known, &unicode_error)
}

fn test_paths_preserve_native_bytes_while_equality_compares_components() ! {
	a := ParsedCommand.from_variant(Read{ cmd: 'cat a', name: 'a', path: std_path.PathBuf.from('dir//./a') })
	b := ParsedCommand.from_variant(Read{ cmd: 'cat a', name: 'a', path: std_path.PathBuf.from('dir/a') })
	assert a == b
	assert a.serialize_json()! == '{"type":"read","cmd":"cat a","name":"a","path":"dir//./a"}'
	assert b.serialize_json()! == '{"type":"read","cmd":"cat a","name":"a","path":"dir/a"}'
	different := ParsedCommand.from_variant(Read{ cmd: 'cat a', name: 'a', path: std_path.PathBuf.from('dir/b') })
	assert a != different
	path_bytes := 'a' + [u8(255)].bytestr()
	invalid := ParsedCommand.from_variant(Read{ cmd: 'cat a', name: 'a', path: std_path.PathBuf.from(path_bytes) })
	if _ := invalid.serialize_json() {
		assert false
	} else {
		assert err.msg() == 'path contains invalid UTF-8 characters'
	}
}

fn test_content_recursion_budget_includes_enclosing_enum() ! {
	within_limit := '{"type":"unknown","cmd":"x","extra":' + '['.repeat(126) + 'null' + ']'.repeat(126) + '}'
	assert ParsedCommand.deserialize_json(&within_limit)! == ParsedCommand.from_variant(Unknown{ cmd: 'x' })
	too_deep := '{"type":"unknown","cmd":"x","extra":' + '['.repeat(127) + 'null' + ']'.repeat(127) + '}'
	message := 'recursion limit exceeded at line 1 column 127'
	assert_command_error(&too_deep, &message)
}
