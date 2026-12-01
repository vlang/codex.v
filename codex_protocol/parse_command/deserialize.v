module parse_command

import serde_json
import std_fmt
import std_path

enum CommandKind {
	read
	list_files
	search
	unknown
}

// serde_derive 1.0.228::enum_internally first extracts the tag through
// TaggedContentVisitor and buffers every non-tag value as Serde Content.
// The chosen struct-variant visitor then checks duplicates and required fields.
// The shared raw adapter prevalidates syntax; error-priority/nested-position
// rebasing remain its existing boundary, independent of this derived visitor.
pub fn ParsedCommand.deserialize_json(text &string) !ParsedCommand {
	value := serde_json.raw_json_value(text)!
	is_sequence := value.text.starts_with('[')
	if !is_sequence && !value.text.starts_with('{') {
		number := serde_json.deserialize_content_number(&value.text)!
		// Under arbitrary_precision, unbounded/decimal/exponent numbers call
		// TaggedContentVisitor::visit_map via NumberDeserializer's private key.
		// The resulting map has no "type" field.
		if number.kind == .map { return error('missing field `type`') }
		return error('invalid type: ${unexpected(&value, false)!}, expected internally tagged enum ParsedCommand')
	}
	fields := if is_sequence { []serde_json.RawJsonField{} } else { value.object_fields()! }
	sequence := if is_sequence { value.sequence_values()! } else { []serde_json.RawJsonValue{} }
	mut kind := CommandKind.read
	mut tag_seen := false
	if is_sequence {
		if sequence.len == 0 { return error('missing field `type`') }
		kind = deserialize_kind(&sequence[0])!
		for index in 1 .. sequence.len { validate_content(&sequence[index])! }
	} else {
		for index in 0 .. fields.len {
			field := &fields[index]
			if field.name == 'type' {
				if tag_seen { return error('duplicate field `type`') }
				kind = deserialize_kind(&field.value)!
				tag_seen = true
			} else {
				validate_content(&field.value)!
			}
		}
		if !tag_seen { return error('missing field `type`') }
	}
	mut cmd := ''
	mut cmd_seen := false
	mut name := ''
	mut name_seen := false
	mut read_path := std_path.PathBuf.from('')
	mut path := ?string(none)
	mut path_seen := false
	mut query := ?string(none)
	mut query_seen := false
	if is_sequence {
		if sequence.len < 2 { return invalid_length(0, kind) }
		cmd = deserialize_string(&sequence[1])!
		match kind {
			.read {
				if sequence.len < 3 { return invalid_length(1, kind) }
				name = deserialize_string(&sequence[2])!
				if sequence.len < 4 { return invalid_length(2, kind) }
				read_path = deserialize_path(&sequence[3])!
				finish_sequence(sequence.len - 1, 3)!
			}
			.list_files {
				if sequence.len < 3 { return invalid_length(1, kind) }
				path = deserialize_optional_string(&sequence[2])!.value
				finish_sequence(sequence.len - 1, 2)!
			}
			.search {
				if sequence.len < 3 { return invalid_length(1, kind) }
				query = deserialize_optional_string(&sequence[2])!.value
				if sequence.len < 4 { return invalid_length(2, kind) }
				path = deserialize_optional_string(&sequence[3])!.value
				finish_sequence(sequence.len - 1, 3)!
			}
			.unknown { finish_sequence(sequence.len - 1, 1)! }
		}
	} else {
		for index in 0 .. fields.len {
			field := &fields[index]
			match field.name {
				'cmd' {
					if cmd_seen { return error('duplicate field `cmd`') }
					cmd = deserialize_string(&field.value)!
					cmd_seen = true
				}
				'name' {
					if kind == .read {
						if name_seen { return error('duplicate field `name`') }
						name = deserialize_string(&field.value)!
						name_seen = true
					}
				}
				'path' {
					if kind != .unknown {
						if path_seen { return error('duplicate field `path`') }
						if kind == .read {
							read_path = deserialize_path(&field.value)!
						} else {
							path = deserialize_optional_string(&field.value)!.value
						}
						path_seen = true
					}
				}
				'query' {
					if kind == .search {
						if query_seen { return error('duplicate field `query`') }
						query = deserialize_optional_string(&field.value)!.value
						query_seen = true
					}
				}
				else {}
			}
		}
		if !cmd_seen { return error('missing field `cmd`') }
		if kind == .read {
			if !name_seen { return error('missing field `name`') }
			if !path_seen { return error('missing field `path`') }
		}
	}
	return ParsedCommand.from_variant(match kind {
		.read { ParsedCommandVariant(Read{ cmd: cmd, name: name, path: read_path }) }
		.list_files { ListFiles{ cmd: cmd, path: path } }
		.search { Search{ cmd: cmd, query: query, path: path } }
		.unknown { Unknown{ cmd: cmd } }
	})
}

fn deserialize_kind(value &serde_json.RawJsonValue) !CommandKind {
	// The direct JSON identifier deserializer accepts only strings; enum index
	// integers belong to Content/Value deserializers, not this text entry point.
	if !value.text.starts_with('"') {
		return error('invalid type: ${unexpected(value, false)!}, expected variant identifier')
	}
	name := value.string_owned()!
	return match name {
		'read' { CommandKind.read }
		'list_files' { CommandKind.list_files }
		'search' { CommandKind.search }
		'unknown' { CommandKind.unknown }
		else {
			return error('unknown variant `${name}`, expected one of `read`, `list_files`, `search`, `unknown`')
		}
	}
}

fn validate_content(value &serde_json.RawJsonValue) ! {
	_ = serde_json.deserialize_content_at_depth(&value.text, 1)!
}

fn unexpected(value &serde_json.RawJsonValue, buffered bool) !string {
	if value.text.starts_with('"') {
		text := value.string_owned()!
		return 'string ${std_fmt.debug_string(&text)}'
	}
	number := serde_json.deserialize_content_number(&value.text)!
	return match number.kind {
		.signed { 'integer `${number.signed_value}`' }
		.unsigned { 'integer `${number.unsigned_value}`' }
		.map {
			if buffered { 'map' } else { 'number' }
		}
		.not_number { value.unexpected() }
	}
}

fn deserialize_string(value &serde_json.RawJsonValue) !string {
	if !value.text.starts_with('"') {
		return error('invalid type: ${unexpected(value, true)!}, expected a string')
	}
	return value.string_owned()
}

fn deserialize_path(value &serde_json.RawJsonValue) !std_path.PathBuf {
	// serde_core::PathBufVisitor expects "path string", unlike StringVisitor.
	if !value.text.starts_with('"') {
		return error('invalid type: ${unexpected(value, true)!}, expected path string')
	}
	return std_path.PathBuf.from(value.string_owned()!)
}

struct OptionalString {
	value ?string
}

fn deserialize_optional_string(value &serde_json.RawJsonValue) !OptionalString {
	if value.text == 'null' { return OptionalString{} }
	return OptionalString{ value: deserialize_string(value)! }
}

fn invalid_length(length int, kind CommandKind) IError {
	name := match kind {
		.read { 'Read' }
		.list_files { 'ListFiles' }
		.search { 'Search' }
		.unknown { 'Unknown' }
	}
	count := match kind {
		.read, .search { 3 }
		.list_files { 2 }
		.unknown { 1 }
	}
	elements := if count == 1 { 'element' } else { 'elements' }
	return error('invalid length ${length}, expected struct variant ParsedCommand::${name} with ${count} ${elements}')
}

fn finish_sequence(actual int, expected int) ! {
	if actual > expected {
		// serde::private::de::ExpectedInSeq uses the singular for one item.
		elements := if expected == 1 { 'element' } else { 'elements' }
		return error('invalid length ${actual}, expected ${expected} ${elements} in sequence')
	}
}
