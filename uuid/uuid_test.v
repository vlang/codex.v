module uuid

import math.bits
import math.unsigned

// Source: uuid 1.20.0 src/lib.rs::tests, native std/v4/v7 feature selection.
fn new() Uuid {
	return Uuid.from_bytes([u8(0xf9), 0x16, 0x8c, 0x5e, 0xce, 0xb2, 0x4f, 0xaa, 0xb6, 0xbf, 0x32,
		0x9b, 0xf3, 0x9f, 0xa1, 0xe4]!)
}

fn new2() Uuid {
	return Uuid.from_bytes([u8(0xf9), 0x16, 0x8c, 0x5e, 0xce, 0xb2, 0x4f, 0xab, 0xb6, 0xbf, 0x32,
		0x9b, 0xf3, 0x9f, 0xa1, 0xe4]!)
}

struct FormatBuffer {
mut:
	bytes []u8
}

fn (mut buffer FormatBuffer) write_str(text &string) ! {
	for index in 0 .. text.len { buffer.bytes << (*text)[index] }
}

fn (mut buffer FormatBuffer) clear() { buffer.bytes.clear() }

// The source's check! macro checks the whole formatted output, including length
// and every character. ASCII UUID output makes byte predicates equivalent.
fn check_text(text &string, expected_len int, upper bool, allow_dash bool) {
	assert text.len == expected_len
	for byte in *text {
		letter := if upper { byte >= `A` && byte <= `Z` } else { byte >= `a` && byte <= `z` }
		assert letter || byte.is_digit() || (allow_dash && byte == `-`)
	}
}

fn test_uuid_compare() {
	uuid1, uuid2 := new(), new2()
	assert uuid1 == uuid1
	assert uuid2 == uuid2
	assert uuid1 != uuid2
	assert uuid2 != uuid1
}

fn test_uuid_default() {
	assert Uuid.default() == Uuid.nil()
}

fn test_uuid_display() {
	value := new()
	text := value.str()
	mut buffer := FormatBuffer{}
	assert text == value.hyphenated().str()
	buffer.clear()
	value.display_fmt(mut buffer) or { panic(err) }
	formatted := buffer.bytes.bytestr()
	check_text(&formatted, 36, false, true)
}

fn test_uuid_lowerhex() {
	mut buffer := FormatBuffer{}
	value := new()
	buffer.clear()
	value.lower_hex_fmt(mut buffer) or { panic(err) }
	formatted := buffer.bytes.bytestr()
	check_text(&formatted, 36, false, true)
}

// noinspection RsAssertEqual
fn test_uuid_operator_eq() {
	uuid1 := new()
	uuid1_dup := uuid1
	uuid2 := new2()
	assert uuid1 == uuid1
	assert uuid1 == uuid1_dup
	assert uuid1_dup == uuid1
	assert uuid1 != uuid2
	assert uuid2 != uuid1
	assert uuid1_dup != uuid2
	assert uuid2 != uuid1_dup
}

fn test_uuid_to_string() {
	value := new()
	text := value.str()
	mut buffer := FormatBuffer{}
	assert text.len == 36
	buffer.clear()
	buffer.write_str(&text) or { panic(err) }
	formatted := buffer.bytes.bytestr()
	check_text(&formatted, 36, false, true)
}

fn test_non_conforming() {
	from_bytes := Uuid.from_bytes([u8(4), 54, 67, 12, 43, 2, 2, 76, 32, 50, 87, 5, 1, 33, 43, 87]!)
	assert from_bytes.get_version() == none
}

fn test_nil() {
	nil_value, not_nil := Uuid.nil(), new()
	assert nil_value.is_nil()
	assert !not_nil.is_nil()
	assert nil_value.get_version() or { panic('version') } == Version.nil
	assert not_nil.get_version() or { panic('version') } == Version.random
	assert nil_value == Builder.from_bytes([16]u8{}).with_version(.nil).into_uuid()
}

fn test_max() {
	max_value, not_max := Uuid.max(), new()
	assert max_value.is_max()
	assert !not_max.is_max()
	assert max_value.get_version() or { panic('version') } == Version.max
	assert not_max.get_version() or { panic('version') } == Version.random
	assert max_value == Builder.from_bytes([16]u8{init: 0xff}).with_version(.max).into_uuid()
}

fn test_predefined_namespaces() {
	assert namespace_dns.hyphenated().str() == '6ba7b810-9dad-11d1-80b4-00c04fd430c8'
	assert namespace_url.hyphenated().str() == '6ba7b811-9dad-11d1-80b4-00c04fd430c8'
	assert namespace_oid.hyphenated().str() == '6ba7b812-9dad-11d1-80b4-00c04fd430c8'
	assert namespace_x500.hyphenated().str() == '6ba7b814-9dad-11d1-80b4-00c04fd430c8'
}

fn test_get_timestamp_unsupported_version() {
	value := new()
	assert Version.mac != value.get_version() or { panic('version') }
	assert Version.sort_mac != value.get_version() or { panic('version') }
	assert Version.sort_rand != value.get_version() or { panic('version') }
	assert value.get_timestamp() == none
}

fn test_get_node_id_unsupported_version() {
	value := new()
	assert Version.mac != value.get_version() or { panic('version') }
	assert Version.sort_mac != value.get_version() or { panic('version') }
	assert value.get_node_id() == none
}

fn test_get_variant() {
	uuid1 := new()
	s2 := '550e8400-e29b-41d4-a716-446655440000'
	s3 := '67e55044-10b1-426f-9247-bb680e5fe0c8'
	s4 := '936DA01F9ABD4d9dC0C702AF85C822A8'
	s5 := 'F9168C5E-CEB2-4faa-D6BF-329BF39FA1E4'
	s6 := 'f81d4fae-7dec-11d0-7765-00a0c91e6bf6'
	uuid2 := Uuid.parse_str(&s2) or { panic(err) }
	uuid3 := Uuid.parse_str(&s3) or { panic(err) }
	uuid4 := Uuid.parse_str(&s4) or { panic(err) }
	uuid5 := Uuid.parse_str(&s5) or { panic(err) }
	uuid6 := Uuid.parse_str(&s6) or { panic(err) }
	assert uuid1.get_variant() == Variant.rfc4122
	assert uuid2.get_variant() == Variant.rfc4122
	assert uuid3.get_variant() == Variant.rfc4122
	assert uuid4.get_variant() == Variant.microsoft
	assert uuid5.get_variant() == Variant.microsoft
	assert uuid6.get_variant() == Variant.ncs
}

fn test_to_simple_string() {
	value := new()
	text := value.simple().str()
	assert text.len == 32
	for byte in text {
		assert byte.is_hex_digit()
	}
}

fn test_hyphenated_string() {
	value := new()
	text := value.hyphenated().str()
	assert text.len == 36
	for byte in text {
		assert byte.is_hex_digit() || byte == `-`
	}
}

fn test_upper_lower_hex() {
	value := new()
	// All twelve source check! cases. Rust alternate (#) formatting is ignored
	// by the UUID formatter, so it calls the same upper/lower method in V.
	outputs := [value.lower_hex(), value.upper_hex(), value.lower_hex(), value.upper_hex(),
		value.hyphenated().upper_hex(), value.simple().upper_hex(), value.hyphenated().upper_hex(),
		value.simple().upper_hex(), value.hyphenated().lower_hex(), value.simple().lower_hex(),
		value.hyphenated().lower_hex(), value.simple().lower_hex()]
	upper := [false, true, false, true, true, true, true, true, false, false, false, false]
	lens := [36, 36, 36, 36, 36, 32, 36, 32, 36, 32, 36, 32]
	for index in 0 .. outputs.len {
		check_text(&outputs[index], lens[index], upper[index], lens[index] == 36)
	}
}

fn test_to_urn_string() {
	value := new()
	text := value.urn().str()
	suffix := text[9..]
	assert text.starts_with('urn:uuid:')
	assert suffix.len == 36
	for byte in suffix {
		assert byte.is_hex_digit() || byte == `-`
	}
}

fn test_to_simple_string_matching() {
	value := new()
	hs := value.hyphenated().str()
	ss := value.simple().str()
	mut bytes := []u8{}
	for byte in hs { if byte != `-` { bytes << byte } }
	hsn := bytes.bytestr()
	assert hsn == ss
}

fn test_string_roundtrip() {
	value := new()
	hs := value.hyphenated().str()
	uuid_hs := Uuid.parse_str(&hs) or { panic(err) }
	assert uuid_hs == value
	ss := value.str()
	uuid_ss := Uuid.parse_str(&ss) or { panic(err) }
	assert uuid_ss == value
}

fn test_from_fields() {
	d1, d2, d3 := u32(0xa1a2a3a4), u16(0xb1b2), u16(0xc1c2)
	d4 := [u8(0xd1), 0xd2, 0xd3, 0xd4, 0xd5, 0xd6, 0xd7, 0xd8]!
	value := Uuid.from_fields(d1, d2, d3, &d4)
	expected := 'a1a2a3a4b1b2c1c2d1d2d3d4d5d6d7d8'
	result := value.simple().str()
	assert result == expected
}

fn test_from_fields_le() {
	d1, d2, d3 := u32(0xa4a3a2a1), u16(0xb2b1), u16(0xc2c1)
	d4 := [u8(0xd1), 0xd2, 0xd3, 0xd4, 0xd5, 0xd6, 0xd7, 0xd8]!
	value := Uuid.from_fields_le(d1, d2, d3, &d4)
	expected := 'a1a2a3a4b1b2c1c2d1d2d3d4d5d6d7d8'
	result := value.simple().str()
	assert result == expected
}

fn test_as_fields() {
	value := new()
	d1, d2, d3, d4 := value.as_fields()
	assert d1 != 0
	assert d2 != 0
	assert d3 != 0
	assert d4.len == 8
	assert d4 != [8]u8{}
}

fn test_fields_roundtrip() {
	d1_in, d2_in, d3_in := u32(0xa1a2a3a4), u16(0xb1b2), u16(0xc1c2)
	d4_in := [u8(0xd1), 0xd2, 0xd3, 0xd4, 0xd5, 0xd6, 0xd7, 0xd8]!
	value := Uuid.from_fields(d1_in, d2_in, d3_in, &d4_in)
	d1_out, d2_out, d3_out, d4_out := value.as_fields()
	assert d1_in == d1_out
	assert d2_in == d2_out
	assert d3_in == d3_out
	assert d4_in == d4_out
}

fn test_fields_le_roundtrip() {
	d1_in, d2_in, d3_in := u32(0xa4a3a2a1), u16(0xb2b1), u16(0xc2c1)
	d4_in := [u8(0xd1), 0xd2, 0xd3, 0xd4, 0xd5, 0xd6, 0xd7, 0xd8]!
	value := Uuid.from_fields_le(d1_in, d2_in, d3_in, &d4_in)
	d1_out, d2_out, d3_out, d4_out := value.to_fields_le()
	assert d1_in == d1_out
	assert d2_in == d2_out
	assert d3_in == d3_out
	assert d4_in == d4_out
}

fn test_fields_le_are_actually_le() {
	d1_in, d2_in, d3_in := u32(0xa1a2a3a4), u16(0xb1b2), u16(0xc1c2)
	d4_in := [u8(0xd1), 0xd2, 0xd3, 0xd4, 0xd5, 0xd6, 0xd7, 0xd8]!
	value := Uuid.from_fields(d1_in, d2_in, d3_in, &d4_in)
	d1_out, d2_out, d3_out, d4_out := value.to_fields_le()
	assert d1_in == bits.reverse_bytes_32(d1_out)
	assert d2_in == bits.reverse_bytes_16(d2_out)
	assert d3_in == bits.reverse_bytes_16(d3_out)
	assert d4_in == d4_out
}

fn test_from_u128() {
	v_in := unsigned.uint128_new(0xd1d2d3d4d5d6d7d8, 0xa1a2a3a4b1b2c1c2)
	value := Uuid.from_u128(v_in)
	assert value.simple().str() == 'a1a2a3a4b1b2c1c2d1d2d3d4d5d6d7d8'
}

fn test_from_u128_le() {
	v_in := unsigned.uint128_new(0xc2c1b2b1a4a3a2a1, 0xd8d7d6d5d4d3d2d1)
	value := Uuid.from_u128_le(v_in)
	assert value.simple().str() == 'a1a2a3a4b1b2c1c2d1d2d3d4d5d6d7d8'
}

fn test_from_u64_pair() {
	high_in, low_in := u64(0xa1a2a3a4b1b2c1c2), u64(0xd1d2d3d4d5d6d7d8)
	value := Uuid.from_u64_pair(high_in, low_in)
	assert value.simple().str() == 'a1a2a3a4b1b2c1c2d1d2d3d4d5d6d7d8'
}

fn test_u128_roundtrip() {
	v_in := unsigned.uint128_new(0xd1d2d3d4d5d6d7d8, 0xa1a2a3a4b1b2c1c2)
	value := Uuid.from_u128(v_in)
	assert value.as_u128() == v_in
}

fn test_u128_le_roundtrip() {
	v_in := unsigned.uint128_new(0xc2c1b2b1a4a3a2a1, 0xd8d7d6d5d4d3d2d1)
	value := Uuid.from_u128_le(v_in)
	assert value.to_u128_le() == v_in
}

fn test_u64_pair_roundtrip() {
	high_in, low_in := u64(0xa1a2a3a4b1b2c1c2), u64(0xd1d2d3d4d5d6d7d8)
	value := Uuid.from_u64_pair(high_in, low_in)
	high_out, low_out := value.as_u64_pair()
	assert high_in == high_out
	assert low_in == low_out
}

fn test_u128_le_is_actually_le() {
	v_in := unsigned.uint128_new(0xd1d2d3d4d5d6d7d8, 0xa1a2a3a4b1b2c1c2)
	value := Uuid.from_u128(v_in)
	v_out := value.to_u128_le()
	reversed := unsigned.uint128_new(bits.reverse_bytes_64(v_out.hi), bits.reverse_bytes_64(v_out.lo))
	assert v_in == reversed
}

fn test_from_slice() {
	bytes := [u8(0xa1), 0xa2, 0xa3, 0xa4, 0xb1, 0xb2, 0xc1, 0xc2, 0xd1, 0xd2, 0xd3, 0xd4, 0xd5,
		0xd6, 0xd7, 0xd8]
	value := Uuid.from_slice(&bytes) or { panic(err) }
	assert value.simple().str() == 'a1a2a3a4b1b2c1c2d1d2d3d4d5d6d7d8'
}

fn test_from_bytes() {
	bytes := [u8(0xa1), 0xa2, 0xa3, 0xa4, 0xb1, 0xb2, 0xc1, 0xc2, 0xd1, 0xd2, 0xd3, 0xd4, 0xd5,
		0xd6, 0xd7, 0xd8]!
	value := Uuid.from_bytes(bytes)
	assert value.simple().str() == 'a1a2a3a4b1b2c1c2d1d2d3d4d5d6d7d8'
}

fn test_as_bytes() {
	value := new()
	ub := value.as_bytes()
	ur := value.as_ref_bytes()
	assert ub.len == 16
	assert ur.len == 16
	assert ub != [16]u8{}
	assert ur != [16]u8{}
}

fn test_convert_vec() {
	value := new()
	ub := value.as_ref_bytes()
	vector := value.into_vec()
	assert vector == ub[..]
	uv := Uuid.try_from_vec(vector) or { panic(err) }
	assert uv == value
}

fn test_bytes_roundtrip() {
	b_in := [u8(0xa1), 0xa2, 0xa3, 0xa4, 0xb1, 0xb2, 0xc1, 0xc2, 0xd1, 0xd2, 0xd3, 0xd4, 0xd5,
		0xd6, 0xd7, 0xd8]!
	bytes := b_in[..]
	value := Uuid.from_slice(&bytes) or { panic(err) }
	b_out := value.as_bytes()
	assert b_in == b_out
}

fn test_bytes_le_roundtrip() {
	bytes := [u8(0xa1), 0xa2, 0xa3, 0xa4, 0xb1, 0xb2, 0xc1, 0xc2, 0xd1, 0xd2, 0xd3, 0xd4, 0xd5,
		0xd6, 0xd7, 0xd8]!
	u1 := Uuid.from_bytes(bytes)
	b_le := u1.to_bytes_le()
	u2 := Uuid.from_bytes_le(b_le)
	assert u1 == u2
}

struct KeyHash {
mut:
	bytes []u8
}

fn (mut state KeyHash) write(bytes &[]u8) {
	for byte in *bytes { state.bytes << byte }
}

fn key(value Uuid) string {
	mut state := KeyHash{}
	value.hash(mut state)
	assert state.bytes.len == 16
	expected := value.as_bytes()
	assert state.bytes == expected[..]
	return state.bytes.bytestr()
}

fn test_iterbytes_impl_for_uuid() {
	// Test-only container adaptation: V has no map[Uuid] key. Feed its native
	// map the exact fixed16-byte input from Uuid.hash. This exercises that Hash
	// and preserves the source's insert/contains assertions; it does not claim
	// to translate Rust HashSet internals or introduce a new hash algorithm.
	mut set := map[string]bool{}
	id1, id2 := new(), new2()
	set[key(id1)] = true
	assert key(id1) in set
	assert key(id2) !in set
}
