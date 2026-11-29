module uuid

import encoding.utf8

// Source: uuid 1.20.0 src/error.rs. V represents ErrorKind's payload variants
// with a private tag and their exact fields so IError retains typed diagnostics.
enum ErrorKind {
	// Invalid character in the UUID string.
	parse_char
	// A simple UUID did not contain 32 characters.
	parse_simple_length
	// A byte array did not contain 16 bytes.
	parse_byte_length
	// A hyphenated UUID did not contain 5 groups.
	parse_group_count
	// A hyphenated UUID had a group that was not the right length.
	parse_group_length
	// The input was not a valid UTF8 string.
	parse_invalid_utf8
	// Some other parsing error occurred.
	parse_other
	// The UUID is nil.
	nil
	// A system time was invalid.
	invalid_system_time
}

// A general error that can occur when working with UUIDs.
// A general error that can occur when working with UUIDs.
pub struct Error {
	kind      ErrorKind
	character rune
	index     int
	len       int
	count     int
	group     int
	detail    string
}

// A string that is guaranteed to fail to parse to a UUID. This lightweight
// error offers no details until into_err is called. Offsets retain the source
// borrowed byte slice without a pointer to a local V slice descriptor.
// A string that is guaranteed to fail to parse to a [`Uuid`].
//
// This type acts as a lightweight error indicator, suggesting
// that the string cannot be parsed but offering no error
// details. To get details, use `InvalidUuid::into_err`.
//
// [`Uuid`]: ../struct.Uuid.html
pub struct InvalidUuid {
	input BorrowedBytes
}

// Converts the lightweight error type into detailed diagnostics.
pub fn (invalid InvalidUuid) into_err() Error {
	// This is a read-only view of the source's borrowed byte slice. V's literal
	// view explicitly does not free the pointer; the parse caller still owns it.
	// No view escapes this method, and the returned Error contains no input borrow.
	input_str := unsafe { (invalid.input.data + invalid.input.start).vstring_literal_with_len(invalid.input.len()) }
	// Check whether or not the input was ever actually a valid UTF8 string.
	if !utf8.validate(input_str.str, input_str.len) {
		return Error{ kind: .parse_invalid_utf8 }
	}
	mut start := 0
	mut end := input_str.len
	mut offset := 0
	mut simple := true
	if input_str.len >= 2 && input_str[0] == `{` && input_str[input_str.len - 1] == `}` {
		start = 1
		end--
		offset = 1
		simple = false
	} else if input_str.starts_with('urn:uuid:') {
		start = 9
		offset = 9
		simple = false
	}
	mut hyphen_count := 0
	mut group_bounds := [4]int{}
	// SAFETY in the source: the byte array came from a valid UTF8 string and
	// is aligned along character boundaries. Keep another non-owning range view.
	uuid_str := unsafe { (input_str.str + start).vstring_literal_with_len(end - start) }
	mut index := 0
	for character in uuid_str.runes_iterator() {
		byte := u8(character)
		if u32(character) - u32(byte) > 0 {
			// Multibyte character.
			return Error{ kind: .parse_char, character: character, index: index + offset + 1 }
		} else if byte == `-` {
			// While we search, also count group breaks.
			if hyphen_count < 4 { group_bounds[hyphen_count] = index }
			hyphen_count++
		} else if !byte.is_hex_digit() {
			// Non-hex character.
			return Error{ kind: .parse_char, character: rune(byte), index: index + offset + 1 }
		}
		// Every surviving character is ASCII, preserving char_indices' byte offset.
		index++
	}
	if hyphen_count == 0 && simple {
		// We tried and failed to parse a simple UUID. All characters are valid,
		// so it MUST have an invalid length.
		return Error{ kind: .parse_simple_length, len: input_str.len }
	} else if hyphen_count != 4 {
		// We tried a hyphenated variant, but there were not 5 groups (4 splits).
		return Error{ kind: .parse_group_count, count: hyphen_count + 1 }
	} else {
		// There are 5 groups, one of them has an incorrect length.
		block_starts := [0, 9, 14, 19, 24]!
		for i in 0 .. 4 {
			if group_bounds[i] != block_starts[i + 1] - 1 {
				return Error{ kind: .parse_group_length, group: i, len: group_bounds[i] - block_starts[i], index: offset + block_starts[i] + 1 }
			}
		}
		// The last group must be too long.
		return Error{ kind: .parse_group_length, group: 4, len: input_str.len - block_starts[4], index: offset + block_starts[4] + 1 }
	}
}

// NOTE: This display implementation is public API; changes must be considered carefully.
pub fn (err &Error) msg() string {
	return match err.kind {
		.parse_char {
			'invalid character: expected an optional prefix of `urn:uuid:` followed by [0-9a-fA-F-], found `${err.character}` at ${err.index}'
		}
		.parse_simple_length {
			'invalid length: expected length 32 for simple format, found ${err.len}'
		}
		.parse_byte_length { 'invalid length: expected 16 bytes, found ${err.len}' }
		.parse_group_count { 'invalid group count: expected 5, found ${err.count}' }
		.parse_group_length {
			expected := [8, 4, 4, 4, 12][err.group]
			'invalid group length in group ${err.group}: expected ${expected}, found ${err.len}'
		}
		.parse_invalid_utf8 { 'non-UTF8 input' }
		.nil { 'the UUID is nil' }
		.parse_other { 'failed to parse a UUID' }
		.invalid_system_time { 'the system timestamp is invalid: ${err.detail}' }
	}
}

pub fn (err &Error) code() int { return 0 }

pub fn (err &Error) str() string { return err.msg() }

pub fn (invalid InvalidUuid) code() int { return 0 }

pub fn (invalid InvalidUuid) msg() string { return invalid.into_err().msg() }

// The source derives Clone for Error. Its only string payload is &'static str;
// V stores that message as a string and clones only at this explicit boundary.
pub fn (err &Error) clone() Error {
	return Error{
		kind:      err.kind
		character: err.character
		index:     err.index
		len:       err.len
		count:     err.count
		group:     err.group
		detail:    err.detail.clone()
	}
}

// A borrowed slice's Clone copies the view, retaining the original byte owner.
pub fn (invalid InvalidUuid) clone() InvalidUuid { return invalid }

// Rust's derived slice equality compares bytes, never the address of the owner.
pub fn (left InvalidUuid) == (right InvalidUuid) bool {
	if left.input.len() != right.input.len() { return false }
	for index in 0 .. left.input.len() {
		if left.input.at(index) != right.input.at(index) { return false }
	}
	return true
}

// Rust derive(Hash) visits the enum discriminant followed by its payload fields
// in declaration order. Keeping the caller's hasher preserves its algorithm.
pub fn (err &Error) hash[H](mut state H) {
	state.write_isize(isize(err.kind))
	match err.kind {
		.parse_char {
			state.write_u32(u32(err.character))
			state.write_usize(uint(err.index))
		}
		.parse_simple_length, .parse_byte_length { state.write_usize(uint(err.len)) }
		.parse_group_count { state.write_usize(uint(err.count)) }
		.parse_group_length {
			state.write_usize(uint(err.group))
			state.write_usize(uint(err.len))
			state.write_usize(uint(err.index))
		}
		.invalid_system_time { state.write_str(&err.detail) }
		.parse_invalid_utf8, .parse_other, .nil {}
	}
}

pub fn (invalid InvalidUuid) hash[H](mut state H) {
	// &[u8] hashes its length prefix, then one raw byte slice. Unlike Uuid's
	// explicit Hash implementation, the lightweight error uses the slice derive.
	state.write_length_prefix(uint(invalid.input.len()))
	mut bytes := unsafe { (invalid.input.data + invalid.input.start).vbytes(invalid.input.len()) }
	bytes.flags = .nofree
	state.write(&bytes)
}

pub struct BorrowedErrorKind {
	owner &Error
}

pub fn (err &Error) debug_fmt[F](mut formatter F) ! {
	name := 'Error'
	kind := BorrowedErrorKind{ owner: err }
	formatter.debug_tuple_field1_finish(&name, &kind)!
}

pub fn (kind &BorrowedErrorKind) debug_fmt[F](mut formatter F) ! {
	err := kind.owner
	match err.kind {
		.parse_char {
			name, character, index := 'ParseChar', 'character', 'index'
			formatter.debug_struct_field2_finish(&name, &character, err.character, &index, uint(err.index))!
		}
		.parse_simple_length, .parse_byte_length {
			name := if err.kind == .parse_simple_length {
				'ParseSimpleLength'
			} else {
				'ParseByteLength'
			}
			len := 'len'
			formatter.debug_struct_field1_finish(&name, &len, uint(err.len))!
		}
		.parse_group_count {
			name, count := 'ParseGroupCount', 'count'
			formatter.debug_struct_field1_finish(&name, &count, uint(err.count))!
		}
		.parse_group_length {
			name, group, len, index := 'ParseGroupLength', 'group', 'len', 'index'
			formatter.debug_struct_field3_finish(&name, &group, uint(err.group), &len, uint(err.len), &index, uint(err.index))!
		}
		.invalid_system_time {
			name := 'InvalidSystemTime'
			formatter.debug_tuple_field1_finish(&name, &err.detail)!
		}
		.parse_invalid_utf8, .parse_other, .nil {
			name := match err.kind {
				.parse_invalid_utf8 { 'ParseInvalidUTF8' }
				.parse_other { 'ParseOther' }
				else { 'Nil' }
			}
			formatter.write_str(&name)!
		}
	}
}

pub fn (invalid InvalidUuid) debug_fmt[F](mut formatter F) ! {
	name := 'InvalidUuid'
	mut bytes := unsafe { (invalid.input.data + invalid.input.start).vbytes(invalid.input.len()) }
	bytes.flags = .nofree
	formatter.debug_tuple_field1_finish(&name, &bytes)!
}

pub fn (err &Error) display_fmt[F](mut formatter F) ! {
	text := err.msg()
	formatter.write_str(&text)!
}
