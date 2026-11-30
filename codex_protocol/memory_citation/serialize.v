module memory_citation

import encoding.utf8
import serde_json

// Explicit serde_derive 1.0.228 expansions retain camelCase field names and
// declaration order. There is no field omission or serde(default) on either type.
pub fn (citation &MemoryCitation) serialize_json() !string {
	mut entries := []string{cap: citation.entries.len}
	for index in 0 .. citation.entries.len { entries << citation.entries[index].serialize_json()! }
	mut rollout_ids := []string{cap: citation.rollout_ids.len}
	for index in 0 .. citation.rollout_ids.len {
		rollout_ids << serde_json.quote_string(&citation.rollout_ids[index])
	}
	return '{"entries":[' + entries.join(',') + '],"rolloutIds":[' + rollout_ids.join(',') + ']}'
}

pub fn (entry &MemoryCitationEntry) serialize_json() !string {
	return '{"path":${serde_json.quote_string(&entry.path)},"lineStart":${entry.line_start},"lineEnd":${entry.line_end},"note":${serde_json.quote_string(&entry.note)}}'
}

pub fn (citation &MemoryCitation) to_json() string {
	return citation.serialize_json() or { panic(err) }
}

pub fn (entry &MemoryCitationEntry) to_json() string {
	return entry.serialize_json() or { panic(err) }
}

// Derived struct visitors accept maps and sequences. Unknown map fields are
// IgnoredAny, known duplicate fields fail, and missing fields fail in declaration
// order. The shared raw adapter prevalidates syntax before visiting fields;
// exact malformed-input error precedence and source positions remain its boundary.
pub fn MemoryCitation.deserialize_json(text &string) !MemoryCitation {
	value := serde_json.raw_json_value(text)!
	if value.text.starts_with('[') {
		sequence := value.sequence_values()!
		if sequence.len < 1 {
			return error('invalid length 0, expected struct MemoryCitation with 2 elements')
		}
		entries := deserialize_entries(&sequence[0])!
		if sequence.len < 2 {
			return error('invalid length 1, expected struct MemoryCitation with 2 elements')
		}
		rollout_ids := deserialize_strings(&sequence[1])!
		if sequence.len > 2 { return error('trailing characters') }
		return MemoryCitation{ entries: entries, rollout_ids: rollout_ids }
	}
	if !value.text.starts_with('{') {
		return error('invalid type: ${value.unexpected()}, expected struct MemoryCitation')
	}
	fields := value.object_fields()!
	mut entries := []MemoryCitationEntry{}
	mut entries_seen := false
	mut rollout_ids := []string{}
	mut rollouts_seen := false
	for index in 0 .. fields.len {
		field := &fields[index]
		validate_utf8(&field.name)!
		match field.name {
			'entries' {
				if entries_seen { return error('duplicate field `entries`') }
				entries = deserialize_entries(&field.value)!
				entries_seen = true
			}
			'rolloutIds' {
				if rollouts_seen { return error('duplicate field `rolloutIds`') }
				rollout_ids = deserialize_strings(&field.value)!
				rollouts_seen = true
			}
			else {}
		}
	}
	if !entries_seen { return error('missing field `entries`') }
	if !rollouts_seen { return error('missing field `rolloutIds`') }
	return MemoryCitation{ entries: entries, rollout_ids: rollout_ids }
}

pub fn MemoryCitationEntry.deserialize_json(text &string) !MemoryCitationEntry {
	value := serde_json.raw_json_value(text)!
	if value.text.starts_with('[') {
		sequence := value.sequence_values()!
		if sequence.len < 1 {
			return error('invalid length 0, expected struct MemoryCitationEntry with 4 elements')
		}
		path := deserialize_string(&sequence[0])!
		if sequence.len < 2 {
			return error('invalid length 1, expected struct MemoryCitationEntry with 4 elements')
		}
		line_start := deserialize_u32(&sequence[1])!
		if sequence.len < 3 {
			return error('invalid length 2, expected struct MemoryCitationEntry with 4 elements')
		}
		line_end := deserialize_u32(&sequence[2])!
		if sequence.len < 4 {
			return error('invalid length 3, expected struct MemoryCitationEntry with 4 elements')
		}
		note := deserialize_string(&sequence[3])!
		if sequence.len > 4 { return error('trailing characters') }
		return MemoryCitationEntry{ path: path, line_start: line_start, line_end: line_end, note: note }
	}
	if !value.text.starts_with('{') {
		return error('invalid type: ${value.unexpected()}, expected struct MemoryCitationEntry')
	}
	fields := value.object_fields()!
	mut path := ''
	mut path_seen := false
	mut line_start := u32(0)
	mut start_seen := false
	mut line_end := u32(0)
	mut end_seen := false
	mut note := ''
	mut note_seen := false
	for index in 0 .. fields.len {
		field := &fields[index]
		validate_utf8(&field.name)!
		match field.name {
			'path' {
				if path_seen { return error('duplicate field `path`') }
				path = deserialize_string(&field.value)!
				path_seen = true
			}
			'lineStart' {
				if start_seen { return error('duplicate field `lineStart`') }
				line_start = deserialize_u32(&field.value)!
				start_seen = true
			}
			'lineEnd' {
				if end_seen { return error('duplicate field `lineEnd`') }
				line_end = deserialize_u32(&field.value)!
				end_seen = true
			}
			'note' {
				if note_seen { return error('duplicate field `note`') }
				note = deserialize_string(&field.value)!
				note_seen = true
			}
			else {}
		}
	}
	if !path_seen { return error('missing field `path`') }
	if !start_seen { return error('missing field `lineStart`') }
	if !end_seen { return error('missing field `lineEnd`') }
	if !note_seen { return error('missing field `note`') }
	return MemoryCitationEntry{ path: path, line_start: line_start, line_end: line_end, note: note }
}

fn deserialize_entries(value &serde_json.RawJsonValue) ![]MemoryCitationEntry {
	values := value.sequence_values()!
	mut entries := []MemoryCitationEntry{cap: values.len}
	for index in 0 .. values.len {
		entries << MemoryCitationEntry.deserialize_json(&values[index].text)!
	}
	return entries
}

fn deserialize_strings(value &serde_json.RawJsonValue) ![]string {
	values := value.sequence_values()!
	mut strings := []string{cap: values.len}
	for index in 0 .. values.len { strings << deserialize_string(&values[index])! }
	return strings
}

fn deserialize_u32(value &serde_json.RawJsonValue) !u32 {
	return serde_json.deserialize_u32(&value.text)
}

fn deserialize_string(value &serde_json.RawJsonValue) !string {
	text := value.string_owned()!
	validate_utf8(&text)!
	return text
}

fn validate_utf8(value &string) ! {
	if !utf8.validate(value.str, value.len) { return error('invalid unicode code point') }
}
