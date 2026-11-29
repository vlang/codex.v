module uuid

import math.unsigned

fn owned(text string) string {
	$if ownership ? {
		return text.to_owned()
	}
	return text.clone()
}

struct RecordedHash {
mut:
	bytes      []u8
	operations []string
}

fn (mut state RecordedHash) write(bytes &[]u8) {
	state.operations << 'bytes:${bytes.len}'
	for byte in *bytes { state.bytes << byte }
}

fn (mut state RecordedHash) write_isize(value isize) { state.operations << 'isize:${value}' }

fn (mut state RecordedHash) write_usize(value uint) { state.operations << 'usize:${value}' }

fn (mut state RecordedHash) write_u32(value u32) { state.operations << 'u32:${value}' }

fn (mut state RecordedHash) write_u64(value u64) { state.operations << 'u64:${value}' }

fn (mut state RecordedHash) write_u8(value u8) { state.operations << 'u8:${value}' }

fn (mut state RecordedHash) write_u128(value unsigned.Uint128) {
	state.operations << 'u128:${value.str()}'
}

fn (mut state RecordedHash) write_length_prefix(value uint) {
	state.operations << 'length:${value}'
}

fn (mut state RecordedHash) write_str(value &string) { state.operations << 'str:${*value}' }

struct RecordedFormatter {
mut:
	fields []string
	fail   bool
}

fn (mut formatter RecordedFormatter) write_str(value &string) ! {
	if formatter.fail { return error('formatter failed') }
	formatter.fields << value.clone()
}

fn (mut formatter RecordedFormatter) debug_tuple_field1_finish[T](name &string, value T) ! {
	if formatter.fail { return error('formatter failed') }
	formatter.fields << name.clone()
	$if T is Uuid {
		formatter.fields << value.str()
	} $else $if T is &BorrowedErrorKind {
		value.debug_fmt(mut formatter)!
	} $else $if T is &string {
		formatter.fields << value.clone()
	} $else $if T is &[]u8 {
		for byte in *value { formatter.fields << byte.str() }
	} $else {
		panic('unexpected Debug payload type')
	}
}

fn (mut formatter RecordedFormatter) debug_struct_field1_finish(name &string, field &string, value uint) ! {
	if formatter.fail { return error('formatter failed') }
	formatter.fields << name.clone()
	formatter.fields << field.clone()
	formatter.fields << value.str()
}

fn (mut formatter RecordedFormatter) debug_struct_field2_finish(name &string, field1 &string, value1 rune, field2 &string, value2 uint) ! {
	if formatter.fail { return error('formatter failed') }
	formatter.fields << name.clone()
	formatter.fields << field1.clone()
	formatter.fields << value1.str()
	formatter.fields << field2.clone()
	formatter.fields << value2.str()
}

fn (mut formatter RecordedFormatter) debug_struct_field3_finish(name &string, field1 &string, value1 uint, field2 &string, value2 uint, field3 &string, value3 uint) ! {
	if formatter.fail { return error('formatter failed') }
	formatter.fields << name.clone()
	formatter.fields << field1.clone()
	formatter.fields << value1.str()
	formatter.fields << field2.clone()
	formatter.fields << value2.str()
	formatter.fields << field3.clone()
	formatter.fields << value3.str()
}

fn (mut formatter RecordedFormatter) debug_struct_field4_finish(name &string, field1 &string, value1 u64, field2 &string, value2 u32, field3 &string, value3 unsigned.Uint128, field4 &string, value4 u8) ! {
	if formatter.fail { return error('formatter failed') }
	formatter.fields << name.clone()
	formatter.fields << field1.clone()
	formatter.fields << value1.str()
	formatter.fields << field2.clone()
	formatter.fields << value2.str()
	formatter.fields << field3.clone()
	formatter.fields << value3.str()
	formatter.fields << field4.clone()
	formatter.fields << value4.str()
}

fn test_parser_borrows_and_uuid_copy_traits_retain_their_owners() {
	text := owned('67e55044-10b1-426f-9247-bb680e5fe0c8')
	value := Uuid.parse_str(&text) or { panic(err) }
	bytes := value.as_bytes()
	slice := bytes[..]
	for _ in 0 .. 2 {
		assert Uuid.parse_str(&text) or { panic(err) } == value
		assert Uuid.from_str(&text) or { panic(err) } == value
		assert Uuid.try_from_str(&text) or { panic(err) } == value
		assert Uuid.try_parse(&text) or { panic(err) } == value
		encoded_bytes := text.bytes()
		assert Uuid.try_parse_ascii(&encoded_bytes) or { panic(err) } == value
		assert Uuid.from_slice(&slice) or { panic(err) } == value
		assert *Uuid.from_bytes_ref(&bytes) == value
		assert voidptr(Uuid.from_bytes_ref(&bytes)) == unsafe { voidptr(&bytes) }
		assert value.clone() == value
		assert value.cmp(value) == 0
		assert value.partial_cmp(value) or { panic('comparison') } == 0
		mut state := RecordedHash{}
		value.hash(mut state)
		assert state.bytes == slice
		assert state.operations == ['bytes:16']
		mut formatter := RecordedFormatter{}
		value.debug_fmt(mut formatter) or { panic(err) }
		value.display_fmt(mut formatter) or { panic(err) }
		value.hyphenated().debug_fmt(mut formatter) or { panic(err) }
		assert formatter.fields.len == 4
		assert formatter.fields[0] == text
		assert formatter.fields[1] == text
		assert formatter.fields[2] == 'Hyphenated'
		assert formatter.fields[3] == text
		assert value.str() == text
	}
	assert Uuid.try_from_string(text.clone()) or { panic(err) } == value
	assert text == '67e55044-10b1-426f-9247-bb680e5fe0c8'
	assert bytes == value.as_bytes()
	mut failing := RecordedFormatter{ fail: true }
	if _ := value.display_fmt(mut failing) {
		assert false
	} else {
		assert err.msg() == 'formatter failed'
	}
	if _ := value.debug_fmt(mut failing) {
		assert false
	} else {
		assert err.msg() == 'formatter failed'
	}
}

fn test_formatter_borrowed_views_preserve_inputs_and_mutable_buffers() {
	text := owned('936da01f-9abd-4d9d-80c7-02af85c822a8')
	value := Uuid.parse_str(&text) or { panic(err) }
	for _ in 0 .. 2 {
		mut buffer := []u8{len: 45, init: `!`}
		assert value.as_hyphenated().encode_lower(mut buffer) == text
		assert buffer[..36].bytestr() == text
		assert buffer[36..].bytestr() == '!!!!!!!!!'
		simple := value.as_simple().encode_lower(mut buffer)
		assert Simple.from_str(&simple) or { panic(err) }.into_uuid() == value
		urn := value.as_urn().encode_lower(mut buffer)
		assert Urn.from_str(&urn) or { panic(err) }.into_uuid() == value
		braced := value.as_braced().encode_upper(mut buffer)
		assert Braced.from_str(&braced) or { panic(err) }.into_uuid() == value
		assert Hyphenated.from_str(&text) or { panic(err) }.into_uuid() == value
		assert *value.as_hyphenated().as_uuid() == value
		assert *value.as_simple().as_ref() == value
		assert *value.as_urn().borrow() == value
		assert buffer.len == 45
	}
	assert value.str() == text
	assert text == '936da01f-9abd-4d9d-80c7-02af85c822a8'
}

fn error_for(input &string) Error {
	Uuid.parse_str(input) or {
		if err is Error { return err.clone() }
		panic('unexpected error type')
	}
	panic('invalid UUID was accepted')
}

struct EmptyOwner {
	value string
}

fn test_invalid_input_borrows_empty_utf8_and_payloads() {
	empty := EmptyOwner{}
	assert error_for(&empty.value) == Error{ kind: .parse_simple_length, len: 0 }
	assert empty.value.len == 0
	empty_bytes := []u8{}
	empty_invalid := InvalidUuid{ input: byte_view(&empty_bytes) }
	assert empty_invalid.into_err() == Error{ kind: .parse_simple_length, len: 0 }
	invalid_utf8 := [u8(0xff), 0x80]
	assert InvalidUuid{ input: byte_view(&invalid_utf8) }.into_err() == Error{ kind: .parse_invalid_utf8 }
	values := [owned(''), owned('!'), owned('urn:uuid:x'), owned('{x}'), owned('𐀀'),
		owned('67e5504410b1426f9247bb680e5fe0c')]
	for index in 0 .. values.len {
		first := error_for(&values[index])
		for _ in 0 .. 2 {
			assert error_for(&values[index]) == first
			copy := first.clone()
			assert copy == first
			assert copy.msg() == first.msg()
			mut original_hash := RecordedHash{}
			mut clone_hash := RecordedHash{}
			first.hash(mut original_hash)
			copy.hash(mut clone_hash)
			assert original_hash.operations == clone_hash.operations
			mut formatter := RecordedFormatter{}
			first.debug_fmt(mut formatter) or { panic(err) }
			assert formatter.fields[0] == 'Error'
		}
	}
	assert values == ['', '!', 'urn:uuid:x', '{x}', '𐀀', '67e5504410b1426f9247bb680e5fe0c']
	bang := owned('!')
	parsed := error_for(&bang)
	assert parsed.msg() == 'invalid character: expected an optional prefix of `urn:uuid:` followed by [0-9a-fA-F-], found `!` at 1'
	mut hasher := RecordedHash{}
	parsed.hash(mut hasher)
	assert hasher.operations == ['isize:0', 'u32:33', 'usize:1']
	mut formatter := RecordedFormatter{}
	parsed.debug_fmt(mut formatter) or { panic(err) }
	assert formatter.fields == ['Error', 'ParseChar', 'character', '!', 'index', '1']
	assert bang == '!'
}

fn test_error_display_hash_and_debug_cover_every_payload_branch() {
	errors := [
		Error{ kind: .parse_simple_length, len: 2 },
		Error{ kind: .parse_byte_length, len: 15 },
		Error{ kind: .parse_group_count, count: 3 },
		Error{ kind: .parse_group_length, group: 4, len: 13, index: 25 },
		Error{ kind: .parse_invalid_utf8 },
		Error{ kind: .parse_other },
		Error{ kind: .nil },
		Error{ kind: .invalid_system_time, detail: 'unable to convert the system tie into a Unix timestamp' },
	]
	expected_messages := [
		'invalid length: expected length 32 for simple format, found 2',
		'invalid length: expected 16 bytes, found 15',
		'invalid group count: expected 5, found 3',
		'invalid group length in group 4: expected 12, found 13',
		'non-UTF8 input',
		'failed to parse a UUID',
		'the UUID is nil',
		'the system timestamp is invalid: unable to convert the system tie into a Unix timestamp',
	]
	expected_hashes := [
		['isize:1', 'usize:2'],
		['isize:2', 'usize:15'],
		['isize:3', 'usize:3'],
		['isize:4', 'usize:4', 'usize:13', 'usize:25'],
		['isize:5'],
		['isize:6'],
		['isize:7'],
		['isize:8', 'str:unable to convert the system tie into a Unix timestamp'],
	]
	expected_debug := [
		['Error', 'ParseSimpleLength', 'len', '2'],
		['Error', 'ParseByteLength', 'len', '15'],
		['Error', 'ParseGroupCount', 'count', '3'],
		['Error', 'ParseGroupLength', 'group', '4', 'len', '13', 'index', '25'],
		['Error', 'ParseInvalidUTF8'],
		['Error', 'ParseOther'],
		['Error', 'Nil'],
		['Error', 'InvalidSystemTime', 'unable to convert the system tie into a Unix timestamp'],
	]
	for index in 0 .. errors.len {
		mut hasher := RecordedHash{}
		errors[index].hash(mut hasher)
		assert hasher.operations == expected_hashes[index]
		mut display := RecordedFormatter{}
		errors[index].display_fmt(mut display) or { panic(err) }
		assert display.fields == [expected_messages[index]]
		mut debug := RecordedFormatter{}
		errors[index].debug_fmt(mut debug) or { panic(err) }
		assert debug.fields == expected_debug[index]
		mut failing := RecordedFormatter{ fail: true }
		if _ := errors[index].display_fmt(mut failing) {
			assert false
		} else {
			assert err.msg() == 'formatter failed'
		}
		if _ := errors[index].debug_fmt(mut failing) {
			assert false
		} else {
			assert err.msg() == 'formatter failed'
		}
	}
}

fn test_invalid_uuid_derived_traits_compare_contents_not_allocation_addresses() {
	first_owner := owned('bad')
	second_owner := owned('bad')
	third_owner := owned('bae')
	first := InvalidUuid{ input: string_view(&first_owner) }
	second := InvalidUuid{ input: string_view(&second_owner) }
	third := InvalidUuid{ input: string_view(&third_owner) }
	assert first == second
	assert first != third
	assert first.clone() == second
	for _ in 0 .. 2 {
		mut first_hash := RecordedHash{}
		mut second_hash := RecordedHash{}
		first.hash(mut first_hash)
		second.hash(mut second_hash)
		assert first_hash.operations == ['length:3', 'bytes:3']
		assert first_hash.bytes == [u8(`b`), `a`, `d`]
		assert first_hash.operations == second_hash.operations
		assert first_hash.bytes == second_hash.bytes
		mut formatter := RecordedFormatter{}
		first.debug_fmt(mut formatter) or { panic(err) }
		assert formatter.fields == ['InvalidUuid', '98', '97', '100']
	}
	assert first_owner == 'bad'
	assert second_owner == 'bad'
	assert third_owner == 'bae'
}

fn test_timestamp_copy_derived_hash_and_debug_fields() {
	timestamp := Timestamp.from_unix_time(12, 34, unsigned.uint128_from_64(56), 7)
	assert timestamp.clone() == timestamp
	mut hasher := RecordedHash{}
	timestamp.hash(mut hasher)
	assert hasher.operations == ['u64:12', 'u32:34', 'u128:56', 'u8:7']
	mut formatter := RecordedFormatter{}
	timestamp.debug_fmt(mut formatter) or { panic(err) }
	assert formatter.fields == ['Timestamp', 'seconds', '12', 'subsec_nanos', '34', 'counter',
		'56', 'usable_counter_bits', '7']
}

fn generate_monotonic_batch() []Uuid {
	mut values := []Uuid{cap: 128}
	mut previous := Uuid.now_v7()
	values << previous
	for _ in 1 .. 128 {
		next := Uuid.now_v7()
		assert previous < next
		values << next
		previous = next
	}
	return values
}

fn test_shared_v7_context_retains_the_source_creation_order_and_thread_safety() {
	// Exercises timestamp.rs's process-static Mutex<ContextV7> boundary. Each
	// thread's creation order must be monotonic; all generated values are unique.
	first := spawn generate_monotonic_batch()
	second := spawn generate_monotonic_batch()
	first_values := first.wait()
	second_values := second.wait()
	mut seen := map[string]bool{}
	for value in first_values {
		text := value.str()
		assert text !in seen
		seen[text] = true
	}
	for value in second_values {
		text := value.str()
		assert text !in seen
		seen[text] = true
	}
	assert seen.len == 256
}
