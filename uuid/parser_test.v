module uuid

// Source: uuid 1.20.0 src/parser.rs::tests; all original error payloads retained.
fn new() Uuid {
	return Uuid.from_bytes([u8(0xf9), 0x16, 0x8c, 0x5e, 0xce, 0xb2, 0x4f, 0xaa, 0xb6, 0xbf, 0x32,
		0x9b, 0xf3, 0x9f, 0xa1, 0xe4]!)
}

fn test_parse_uuid_v4_valid() {
	input_1 := '67e55044-10b1-426f-9247-bb680e5fe0c8'
	from_hyphenated := Uuid.parse_str(&input_1) or { panic(err) }
	input_2 := '67e5504410b1426f9247bb680e5fe0c8'
	from_simple := Uuid.parse_str(&input_2) or { panic(err) }
	input_3 := 'urn:uuid:67e55044-10b1-426f-9247-bb680e5fe0c8'
	from_urn := Uuid.parse_str(&input_3) or { panic(err) }
	input_4 := '{67e55044-10b1-426f-9247-bb680e5fe0c8}'
	from_guid := Uuid.parse_str(&input_4) or { panic(err) }
	assert from_hyphenated == from_simple
	assert from_hyphenated == from_urn
	assert from_hyphenated == from_guid
	valid := ['00000000000000000000000000000000', '67e55044-10b1-426f-9247-bb680e5fe0c8',
		'F9168C5E-CEB2-4faa-B6BF-329BF39FA1E4', '67e5504410b1426f9247bb680e5fe0c8',
		'01020304-1112-2122-3132-414243444546', 'urn:uuid:67e55044-10b1-426f-9247-bb680e5fe0c8',
		'{6d93bade-bd9f-4e13-8914-9474e1e3567b}']
	for value in valid { Uuid.parse_str(&value) or { panic(err) } }
	// Nil.
	nil_value := Uuid.nil()
	input_5 := '00000000000000000000000000000000'
	assert Uuid.parse_str(&input_5) or { panic(err) } == nil_value
	input_6 := '00000000-0000-0000-0000-000000000000'
	assert Uuid.parse_str(&input_6) or { panic(err) } == nil_value
}

struct ParseFailure {
	input    string
	expected Error
}

fn test_parse_uuid_v4_invalid() {
	// Invalid. These are the source's individual assertions grouped as fixtures.
	// Source tuple rationale: (group, found, expecting).
	cases := [
		ParseFailure{ input: '', expected: Error{ kind: .parse_simple_length, len: 0 } },
		ParseFailure{ input: '!', expected: Error{ kind: .parse_char, character: `!`, index: 1 } },
		ParseFailure{ input: 'F9168C5E-CEB2-4faa-B6BF-329BF39FA1E45', expected: Error{ kind: .parse_group_length, group: 4, len: 13, index: 25 } },
		ParseFailure{ input: 'F9168C5E-CEB2-4faa-BBF-329BF39FA1E4', expected: Error{ kind: .parse_group_length, group: 3, len: 3, index: 20 } },
		ParseFailure{ input: 'F9168C5E-CEB2-4faa-BGBF-329BF39FA1E4', expected: Error{ kind: .parse_char, character: `G`, index: 21 } },
		ParseFailure{ input: 'F9168C5E-CEB2F4faaFB6BFF329BF39FA1E4', expected: Error{ kind: .parse_group_count, count: 2 } },
		ParseFailure{ input: 'F9168C5E-CEB2-4faaFB6BFF329BF39FA1E4', expected: Error{ kind: .parse_group_count, count: 3 } },
		ParseFailure{ input: 'F9168C5E-CEB2-4faa-B6BFF329BF39FA1E4', expected: Error{ kind: .parse_group_count, count: 4 } },
		ParseFailure{ input: 'F9168C5E-CEB2-4faa', expected: Error{ kind: .parse_group_count, count: 3 } },
		ParseFailure{ input: 'F9168C5E-CEB2-4faaXB6BFF329BF39FA1E4', expected: Error{ kind: .parse_char, character: `X`, index: 19 } },
		ParseFailure{ input: '{F9168C5E-CEB2-4faa9B6BFF329BF39FA1E41', expected: Error{ kind: .parse_char, character: `{`, index: 1 } },
		ParseFailure{ input: '{F9168C5E-CEB2-4faa9B6BFF329BF39FA1E41}', expected: Error{ kind: .parse_group_count, count: 3 } },
		ParseFailure{ input: 'F9168C5E-CEB-24fa-eB6BFF32-BF39FA1E4', expected: Error{ kind: .parse_group_length, group: 1, len: 3, index: 10 } },
		ParseFailure{ input: '01020304-1112-2122-3132-41424344', expected: Error{ kind: .parse_group_length, group: 4, len: 8, index: 25 } },
		ParseFailure{ input: '67e5504410b1426f9247bb680e5fe0c', expected: Error{ kind: .parse_simple_length, len: 31 } },
		ParseFailure{ input: '67e5504410b1426f9247bb680e5fe0c88', expected: Error{ kind: .parse_simple_length, len: 33 } },
		ParseFailure{ input: '67e5504410b1426f9247bb680e5fe0cg8', expected: Error{ kind: .parse_char, character: `g`, index: 32 } },
		ParseFailure{ input: '67e5504410b1426%9247bb680e5fe0c8', expected: Error{ kind: .parse_char, character: `%`, index: 16 } },
		ParseFailure{ input: '231231212212423424324323477343246663', expected: Error{ kind: .parse_simple_length, len: 36 } },
		ParseFailure{ input: '{00000000000000000000000000000000}', expected: Error{ kind: .parse_group_count, count: 1 } },
		ParseFailure{ input: '67e5504410b1426f9247bb680e5fe0c', expected: Error{ kind: .parse_simple_length, len: 31 } },
		ParseFailure{ input: '67e550X410b1426f9247bb680e5fe0cd', expected: Error{ kind: .parse_char, character: `X`, index: 7 } },
		ParseFailure{ input: '67e550-4105b1426f9247bb680e5fe0c', expected: Error{ kind: .parse_group_count, count: 2 } },
		ParseFailure{ input: 'F9168C5E-CEB2-4faa-B6BF1-02BF39FA1E4', expected: Error{ kind: .parse_group_length, group: 3, len: 5, index: 20 } },
		ParseFailure{ input: '򼼼', expected: Error{ kind: .parse_char, character: rune(0xbcf3c), index: 1 } },
	]
	for case in cases {
		Uuid.parse_str(&case.input) or {
			if err is Error {
				assert err == case.expected
				continue
			}
			panic('unexpected error type: ${err}')
		}
		panic('invalid UUID was accepted: ${case.input}')
	}
}

fn test_roundtrip_default() {
	uuid_orig := new()
	orig_str := uuid_orig.str()
	uuid_out := Uuid.parse_str(&orig_str) or { panic(err) }
	assert uuid_orig == uuid_out
}

fn test_roundtrip_hyphenated() {
	uuid_orig := new()
	orig_str := uuid_orig.hyphenated().str()
	uuid_out := Uuid.parse_str(&orig_str) or { panic(err) }
	assert uuid_orig == uuid_out
}

fn test_roundtrip_simple() {
	uuid_orig := new()
	orig_str := uuid_orig.simple().str()
	uuid_out := Uuid.parse_str(&orig_str) or { panic(err) }
	assert uuid_orig == uuid_out
}

fn test_roundtrip_urn() {
	uuid_orig := new()
	orig_str := uuid_orig.urn().str()
	uuid_out := Uuid.parse_str(&orig_str) or { panic(err) }
	assert uuid_orig == uuid_out
}

fn test_roundtrip_braced() {
	uuid_orig := new()
	orig_str := uuid_orig.braced().str()
	uuid_out := Uuid.parse_str(&orig_str) or { panic(err) }
	assert uuid_orig == uuid_out
}

fn test_roundtrip_parse_urn() {
	uuid_orig := new()
	orig_str := uuid_orig.urn().str()
	bytes := orig_str.bytes()
	uuid_out := Uuid.from_bytes(parse_urn(byte_view(&bytes)) or { panic(err) })
	assert uuid_orig == uuid_out
}

fn test_roundtrip_parse_braced() {
	uuid_orig := new()
	orig_str := uuid_orig.braced().str()
	bytes := orig_str.bytes()
	uuid_out := Uuid.from_bytes(parse_braced(byte_view(&bytes)) or { panic(err) })
	assert uuid_orig == uuid_out
}

fn test_try_parse_ascii_non_utf8() {
	input := '67e55044-10b1-426f-9247-bb680e5\0e0c8'.bytes()
	Uuid.try_parse_ascii(&input) or { return }
	panic('non-ASCII UUID was accepted')
}
