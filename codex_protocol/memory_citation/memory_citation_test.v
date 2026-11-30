module memory_citation

fn test_runtime_serde_preserves_arrays_camel_case_and_full_u32_values() ! {
	citation := MemoryCitation{
		entries:     [
			MemoryCitationEntry{ path: 'notes/é.md', line_start: 4294967295, line_end: 0, note: 'quoted "note"\n' },
			MemoryCitationEntry{ path: 'second', line_start: 1, line_end: 2, note: '' },
		]
		rollout_ids: ['first', 'second']
	}
	wire := '{"entries":[{"path":"notes/é.md","lineStart":4294967295,"lineEnd":0,"note":"quoted \\"note\\"\\n"},{"path":"second","lineStart":1,"lineEnd":2,"note":""}],"rolloutIds":["first","second"]}'
	assert citation.serialize_json()! == wire
	assert MemoryCitation.deserialize_json(&wire)! == citation
	sequence := '[[["notes/é.md",4294967295,0,"quoted \\"note\\"\\n"],["second",1,2,""]],["first","second"]]'
	assert MemoryCitation.deserialize_json(&sequence)! == citation
	assert citation.to_json() == wire
	assert citation.entries[0].to_json() == citation.entries[0].serialize_json()!
	assert MemoryCitation{}.serialize_json()! == '{"entries":[],"rolloutIds":[]}'
}

fn test_required_fields_duplicates_nulls_and_sequence_lengths() {
	for pair in [
		['{}', 'missing field `entries`'],
		['{"entries":[]}', 'missing field `rolloutIds`'],
		['{"entries":[],"rollout_ids":[]}', 'missing field `rolloutIds`'],
		['{"entries":null,"rolloutIds":[]}', 'invalid type: null, expected a sequence'],
		['{"entries":[],"entries":[],"rolloutIds":[]}', 'duplicate field `entries`'],
		['{"entries":[],"rolloutIds":[],"rolloutIds":[]}', 'duplicate field `rolloutIds`'],
		['{"entries":[],"rolloutIds":[null]}', 'invalid type: null, expected a string'],
		['[]', 'invalid length 0, expected struct MemoryCitation with 2 elements'],
		['[[]]', 'invalid length 1, expected struct MemoryCitation with 2 elements'],
		['[[],[],0]', 'trailing characters'],
		['false', 'invalid type: boolean `false`, expected struct MemoryCitation'],
	] {
		if _ := MemoryCitation.deserialize_json(&pair[0]) {
			assert false
		} else {
			assert err.msg() == pair[1]
		}
	}
	for pair in [
		['{}', 'missing field `path`'],
		['{"path":"p"}', 'missing field `lineStart`'],
		['{"path":"p","lineStart":0}', 'missing field `lineEnd`'],
		['{"path":"p","lineStart":0,"lineEnd":0}', 'missing field `note`'],
		['{"path":"p","path":"q","lineStart":0,"lineEnd":0,"note":"n"}', 'duplicate field `path`'],
		['{"path":"p","lineStart":0,"lineStart":1,"lineEnd":0,"note":"n"}',
			'duplicate field `lineStart`'],
		['{"path":"p","lineStart":0,"lineEnd":0,"lineEnd":1,"note":"n"}', 'duplicate field `lineEnd`'],
		['{"path":"p","lineStart":0,"lineEnd":0,"note":"n","note":"m"}', 'duplicate field `note`'],
		['[]', 'invalid length 0, expected struct MemoryCitationEntry with 4 elements'],
		['["p"]', 'invalid length 1, expected struct MemoryCitationEntry with 4 elements'],
		['["p",0]', 'invalid length 2, expected struct MemoryCitationEntry with 4 elements'],
		['["p",0,0]', 'invalid length 3, expected struct MemoryCitationEntry with 4 elements'],
		['["p",0,0,"n",0]', 'trailing characters'],
	] {
		if _ := MemoryCitationEntry.deserialize_json(&pair[0]) {
			assert false
		} else {
			assert err.msg() == pair[1]
		}
	}
}

fn test_u32_visitor_preserves_range_and_direct_number_classification() {
	for pair in [
		['-1', 'invalid value: integer `-1`, expected u32 at line 1 column 2'],
		['4294967296', 'invalid value: integer `4294967296`, expected u32 at line 1 column 10'],
		['18446744073709551615',
			'invalid value: integer `18446744073709551615`, expected u32 at line 1 column 20'],
		['-0', 'invalid type: floating point `-0.0`, expected u32 at line 1 column 2'],
		['1.0', 'invalid type: floating point `1.0`, expected u32 at line 1 column 3'],
		['1e0', 'invalid type: floating point `1.0`, expected u32 at line 1 column 3'],
		['null', 'invalid type: null, expected u32 at line 1 column 4'],
		['"1"', 'invalid type: string "1", expected u32 at line 1 column 3'],
	] {
		wire := '{"path":"p","lineStart":${pair[0]},"lineEnd":0,"note":"n"}'
		if _ := MemoryCitationEntry.deserialize_json(&wire) {
			assert false
		} else {
			assert err.msg() == pair[1]
		}
	}
}

fn test_unknown_fields_are_ignored_and_known_strings_require_utf8() ! {
	wire := '{"entries":[],"rolloutIds":[],"future":1e99999,"future":{"nested":[null,false]}}'
	assert MemoryCitation.deserialize_json(&wire)! == MemoryCitation{}
	entry_wire := '{"path":"p","lineStart":0,"lineEnd":0,"note":"n","future":1e99999}'
	assert MemoryCitationEntry.deserialize_json(&entry_wire)! == MemoryCitationEntry{ path: 'p', note: 'n' }
	invalid := [u8(0xff)].bytestr()
	// SliceRead validates UTF-8 after consuming the closing quote. Known
	// string values are parsed from their raw field slices; object keys are
	// parsed in the containing raw object. Keep those exact byte coordinates.
	for pair in [
		['{"entries":[],"rolloutIds":["${invalid}"]}', 'invalid unicode code point at line 1 column 3'],
		['{"entries":[],"rolloutIds":[],"${invalid}":null}',
			'invalid unicode code point at line 1 column 33'],
		['{"entries":[{"path":"${invalid}","lineStart":0,"lineEnd":0,"note":"n"}],"rolloutIds":[]}',
			'invalid unicode code point at line 1 column 3'],
	] {
		if _ := MemoryCitation.deserialize_json(&pair[0]) {
			assert false
		} else {
			assert err.msg() == pair[1]
		}
	}
	// IgnoredAny skips string bytes; it does not invoke String's UTF-8 visitor.
	ignored_invalid := '{"entries":[],"rolloutIds":[],"future":"${invalid}"}'
	assert MemoryCitation.deserialize_json(&ignored_invalid)! == MemoryCitation{}
}
