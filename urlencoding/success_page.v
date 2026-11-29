module urlencoding

import strings

// Translated from urlencoding 2.1.3 src/enc.rs (crate checksum
// daf8dba3b7eb870caf1ddeed7bc9d2a049f3cfdfae7cb521b087cc33ae4c49da).
// This is the encode(&str) call path, specialized to its borrowed UTF-8 owner.
// The source's as_bytes() remains a view of that owner, without a byte-vector copy.
pub struct EncodedString {
pub:
	is_borrowed bool
	borrowed    &string = unsafe { nil }
mut:
	owned string
}

pub fn (value &EncodedString) as_str() &string {
	if value.is_borrowed { return value.borrowed }
	return &value.owned
}

// Cow<str>::into_owned moves an encoded string or clones a borrowed string.
pub fn (value EncodedString) into_owned() string {
	if value.is_borrowed { return value.borrowed.clone() }
	return value.owned
}

// Percent-encodes every byte except alphanumerics and -, _, ., ~.
// Assumes UTF-8 encoding. Call into_owned() if an owned string is needed.
pub fn encode(data &string) EncodedString {
	return success_page_encode_binary(data)
}

fn success_page_encode_binary(data &string) EncodedString {
	// Add maybe extra capacity, but try not to exceed allocator's bucket size.
	mut escaped := strings.new_builder(data.len | 15)
	unmodified := success_page_append_string(data, mut escaped, true)
	if unmodified {
		// encode_into has checked it is ASCII.
		unsafe { escaped.free() }
		return EncodedString{ is_borrowed: true, borrowed: data }
	}
	return EncodedString{ owned: escaped.str() }
}

fn success_page_append_string(data &string, mut escaped strings.Builder, may_skip bool) bool {
	return success_page_encode_into(data, may_skip, mut escaped)
}

// The source's infallible push_str closure is specialized to strings.Builder.
fn success_page_encode_into(data &string, may_skip_write bool, mut escaped strings.Builder) bool {
	mut pushed := false
	mut start := 0
	for {
		// Fast path to skip safe chars at the beginning of the remaining string.
		mut ascii_end := start
		for ascii_end < data.len {
			c := (*data)[ascii_end]
			if !((c >= `0` && c <= `9`) || (c >= `A` && c <= `Z`)
				|| (c >= `a` && c <= `z`) || c in [`-`, `.`, `_`, `~`]) {
				break
			}
			ascii_end++
		}
		if ascii_end >= data.len && !pushed && may_skip_write { return true }
		pushed = true
		if ascii_end > start { escaped.write_string((*data)[start..ascii_end]) }
		if ascii_end == data.len { break }
		byte := (*data)[ascii_end]
		escaped.write_u8(`%`)
		escaped.write_u8(success_page_to_hex_digit(byte >> 4))
		escaped.write_u8(success_page_to_hex_digit(byte & 15))
		start = ascii_end + 1
	}
	return false
}

fn success_page_to_hex_digit(digit u8) u8 {
	return if digit <= 9 { `0` + digit } else { `A` - 10 + digit }
}
