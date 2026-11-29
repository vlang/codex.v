module url

import strings

// Copyright 2013-2016 The rust-url developers. Translated portions are used
// under the MIT option; see LICENSE-RUST-URL-MIT, LICENSE-FORM-URLENCODED-MIT,
// and LICENSE-RUST-MIT.
// Selected URL operations translated from url 2.5.8, form_urlencoded 1.2.2,
// and percent-encoding 2.3.2 at rust-url d6ea13c5f8e7e6e627f6390161b3e185bda5e5ce.
// Url already stores individual owned components in this V repository. Clone
// duplicates each component at the same source Clone boundary.
pub fn (value &Url) clone() Url {
	return Url{
		scheme:       value.scheme.clone()
		authority:    value.authority
		host:         value.host.clone()
		username:     value.username.clone()
		password:     value.password.clone()
		path:         value.path.clone()
		opaque:       value.opaque
		has_query:    value.has_query
		query:        value.query.clone()
		has_fragment: value.has_fragment
		fragment:     value.fragment.clone()
	}
}

// URLs compare like their serialization (url/src/lib.rs::PartialEq).
pub fn (left &Url) == (right &Url) bool {
	return left.to_string() == right.to_string()
}

// From<Url> for String consumes the URL. Component storage requires assembling
// the serialization rather than moving one existing serialization field.
pub fn (value Url) into_string() string {
	return value.to_string()
}

// Return the URL path as a percent-encoded string, borrowing its owner.
pub fn (value &Url) path() &string {
	return &value.path
}

// Return the URL query, if any, as a percent-encoded string.
pub fn (value &Url) query() BorrowedString {
	if value.has_query { return BorrowedString{ has_value: true, value: &value.query } }
	return BorrowedString{}
}

const success_page_empty_query = ''

// Parse the query as application/x-www-form-urlencoded key/value pairs.
pub fn (value &Url) query_pairs() QueryPairs {
	query := value.query()
	return QueryPairs{ input: if query.has_value { query.value } else { &success_page_empty_query } }
}

// form_urlencoded::Parse borrows its input and advances an iterator cursor.
pub struct QueryPairs {
	input &string
mut:
	position int
}

pub struct QueryPair {
pub:
	key   QueryComponent
	value QueryComponent
}

// Cow<str> uses an owner plus byte range for the borrowed variant because a V
// string slice itself cannot be returned as a resource-bearing borrowed value.
pub struct QueryComponent {
pub:
	is_owned bool
	owner    &string = unsafe { nil }
	start    int
	end      int
mut:
	owned string
}

pub fn (value &QueryComponent) equals(other &string) bool {
	if value.is_owned { return value.owned == *other }
	if value.end - value.start != other.len { return false }
	for index in 0 .. other.len {
		if (*value.owner)[value.start + index] != (*other)[index] { return false }
	}
	return true
}

pub fn (value QueryComponent) into_owned() string {
	if value.is_owned { return value.owned }
	// V's substring operation already performs Cow::into_owned's allocation.
	return (*value.owner)[value.start..value.end]
}

pub fn (mut pairs QueryPairs) next() ?QueryPair {
	for {
		if pairs.position == pairs.input.len { return none }
		start := pairs.position
		mut end := start
		for end < pairs.input.len && (*pairs.input)[end] != `&` { end++ }
		pairs.position = if end < pairs.input.len { end + 1 } else { end }
		if start == end { continue }
		mut separator := start
		for separator < end && (*pairs.input)[separator] != `=` { separator++ }
		value_start := if separator < end { separator + 1 } else { end }
		return QueryPair{
			key:   success_page_form_decode(pairs.input, start, separator)
			value: success_page_form_decode(pairs.input, value_start, end)
		}
	}
	return none
}

// UrlQuery retains a mutable URL borrow. Because components are separate,
// the fragment stays in its owner throughout query mutation: Rust's temporary
// take_fragment/Drop restoration requires no separate allocation here.
pub struct QuerySerializer {
mut:
	value &Url
}

// The source creates an empty query if absent. Clearing a serializer keeps '?'.
pub fn (mut value Url) query_pairs_mut() QuerySerializer {
	if !value.has_query {
		value.has_query = true
		value.query = ''.clone()
	}
	return QuerySerializer{ value: &value }
}

// Serialize and append a name/value pair (form_urlencoded::append_pair).
pub fn (mut serializer QuerySerializer) append_pair(name &string, value &string) &QuerySerializer {
	mut encoded := strings.new_builder(name.len + value.len + 1)
	if serializer.value.query.len > 0 { encoded.write_u8(`&`) }
	success_page_append_encoded(name, mut encoded)
	encoded.write_u8(`=`)
	success_page_append_encoded(value, mut encoded)
	serializer.value.query += encoded.str()
	return &serializer
}

// Remove existing name/value pairs while retaining the present empty query.
pub fn (mut serializer QuerySerializer) clear() &QuerySerializer {
	serializer.value.query = ''.clone()
	return &serializer
}

// byte_serialize/ByteSerialize::next, specialized to String::extend's target.
// No encoding override is installed by Url::query_pairs_mut.
fn success_page_append_encoded(input &string, mut output strings.Builder) {
	mut position := 0
	for position < input.len {
		first := (*input)[position]
		if !success_page_byte_serialized_unchanged(first) {
			position++
			if first == ` ` {
				output.write_u8(`+`)
			} else {
				output.write_string(success_page_percent_encode_byte(first))
			}
			continue
		}
		start := position
		position++
		for position < input.len && success_page_byte_serialized_unchanged((*input)[position]) {
			position++
		}
		// byte_serialized_unchanged checks a subset of UTF-8 (ASCII), so no
		// second UTF-8 check is needed before copying the unchanged slice.
		output.write_string((*input)[start..position])
	}
}

fn success_page_byte_serialized_unchanged(byte u8) bool {
	return byte in [`*`, `-`, `.`, `_`] || (byte >= `0` && byte <= `9`)
		|| (byte >= `A` && byte <= `Z`) || (byte >= `a` && byte <= `z`)
}

// percent_encoding::percent_encode_byte's exact static table. V returns an
// owned three-byte string for the Rust &'static str slice return boundary.
const success_page_enc_table = '%00%01%02%03%04%05%06%07%08%09%0A%0B%0C%0D%0E%0F' +
	'%10%11%12%13%14%15%16%17%18%19%1A%1B%1C%1D%1E%1F' +
	'%20%21%22%23%24%25%26%27%28%29%2A%2B%2C%2D%2E%2F' +
	'%30%31%32%33%34%35%36%37%38%39%3A%3B%3C%3D%3E%3F' +
	'%40%41%42%43%44%45%46%47%48%49%4A%4B%4C%4D%4E%4F' +
	'%50%51%52%53%54%55%56%57%58%59%5A%5B%5C%5D%5E%5F' +
	'%60%61%62%63%64%65%66%67%68%69%6A%6B%6C%6D%6E%6F' +
	'%70%71%72%73%74%75%76%77%78%79%7A%7B%7C%7D%7E%7F' +
	'%80%81%82%83%84%85%86%87%88%89%8A%8B%8C%8D%8E%8F' +
	'%90%91%92%93%94%95%96%97%98%99%9A%9B%9C%9D%9E%9F' +
	'%A0%A1%A2%A3%A4%A5%A6%A7%A8%A9%AA%AB%AC%AD%AE%AF' +
	'%B0%B1%B2%B3%B4%B5%B6%B7%B8%B9%BA%BB%BC%BD%BE%BF' +
	'%C0%C1%C2%C3%C4%C5%C6%C7%C8%C9%CA%CB%CC%CD%CE%CF' +
	'%D0%D1%D2%D3%D4%D5%D6%D7%D8%D9%DA%DB%DC%DD%DE%DF' +
	'%E0%E1%E2%E3%E4%E5%E6%E7%E8%E9%EA%EB%EC%ED%EE%EF' +
	'%F0%F1%F2%F3%F4%F5%F6%F7%F8%F9%FA%FB%FC%FD%FE%FF'

fn success_page_percent_encode_byte(byte u8) string {
	start := int(byte) * 3
	return success_page_enc_table[start..start + 3]
}

// Internal Cow<[u8]> keeps either the original borrowed range or decoded bytes.
struct SuccessPageFormBytes {
	owner    &string = unsafe { nil }
	start    int
	end      int
	is_owned bool
	bytes    []u8
}

fn (value &SuccessPageFormBytes) len() int {
	return if value.is_owned { value.bytes.len } else { value.end - value.start }
}

fn (value &SuccessPageFormBytes) at(index int) u8 {
	return if value.is_owned { value.bytes[index] } else { (*value.owner)[value.start + index] }
}

fn success_page_form_decode(input &string, start int, end int) QueryComponent {
	replaced := success_page_replace_plus(input, start, end)
	decoded := success_page_percent_decode(replaced)
	return success_page_decode_utf8_lossy(decoded)
}

// Replace b'+' with b' ' (form_urlencoded::replace_plus).
fn success_page_replace_plus(input &string, start int, end int) SuccessPageFormBytes {
	mut first := start
	for first < end && (*input)[first] != `+` { first++ }
	if first == end { return SuccessPageFormBytes{ owner: input, start: start, end: end } }
	mut replaced := []u8{cap: end - start}
	for index in start .. end { replaced << (*input)[index] }
	replaced[first - start] = ` `
	for index in first - start + 1 .. replaced.len {
		if replaced[index] == `+` { replaced[index] = ` ` }
	}
	return SuccessPageFormBytes{ is_owned: true, bytes: replaced }
}

// char::to_digit(16) for the ASCII bytes read by after_percent_sign.
fn success_page_hex(byte u8) ?u8 {
	if byte >= `0` && byte <= `9` { return byte - `0` }
	if byte >= `a` && byte <= `f` { return byte - `a` + 10 }
	if byte >= `A` && byte <= `F` { return byte - `A` + 10 }
	return none
}

fn success_page_after_percent_sign(input &SuccessPageFormBytes, position int) ?u8 {
	if position + 2 >= input.len() { return none }
	high := success_page_hex(input.at(position + 1))?
	low := success_page_hex(input.at(position + 2))?
	return high * 0x10 + low
}

// percent_encoding::PercentDecode::if_any and Iterator::next. Malformed '%'
// sequences do not consume their following bytes; no escape means no allocation.
fn success_page_percent_decode(input SuccessPageFormBytes) SuccessPageFormBytes {
	mut first := 0
	mut first_decoded := u8(0)
	mut found := false
	for first < input.len() {
		if input.at(first) == `%` {
			if byte := success_page_after_percent_sign(&input, first) {
				first_decoded = byte
				found = true
				break
			}
		}
		first++
	}
	if !found { return input }
	mut decoded := []u8{cap: input.len()}
	for index in 0 .. first { decoded << input.at(index) }
	decoded << first_decoded
	mut position := first + 3
	for position < input.len() {
		byte := input.at(position)
		if byte == `%` {
			if escaped := success_page_after_percent_sign(&input, position) {
				decoded << escaped
				position += 3
				continue
			}
		}
		decoded << byte
		position++
	}
	return SuccessPageFormBytes{ is_owned: true, bytes: decoded }
}

// String::from_utf8_lossy, Rust 1.95.0 library/alloc/src/string.rs. Valid owned
// decoded bytes become an owned V string; the borrowed case keeps its owner.
fn success_page_decode_utf8_lossy(input SuccessPageFormBytes) QueryComponent {
	first := success_page_utf8_chunk(&input, 0)
	if first.valid_end == input.len() {
		if input.is_owned { return QueryComponent{ is_owned: true, owned: input.bytes.bytestr() } }
		return QueryComponent{ owner: input.owner, start: input.start, end: input.end }
	}
	mut result := strings.new_builder(input.len())
	for index in 0 .. first.valid_end { result.write_u8(input.at(index)) }
	result.write_string('�')
	mut position := first.end
	for position < input.len() {
		chunk := success_page_utf8_chunk(&input, position)
		for index in position .. chunk.valid_end { result.write_u8(input.at(index)) }
		if chunk.valid_end != chunk.end { result.write_string('�') }
		position = chunk.end
	}
	return QueryComponent{ is_owned: true, owned: result.str() }
}

struct SuccessPageUtf8Chunk {
	valid_end int
	end       int
}

// Rust 1.95.0 core/src/str/lossy.rs Utf8Chunks::next, using absolute offsets
// for its borrowed slices. UTF8_CHAR_WIDTH is represented by its byte ranges.
fn success_page_utf8_chunk(input &SuccessPageFormBytes, start int) SuccessPageUtf8Chunk {
	mut i := start
	mut valid_up_to := start
	for i < input.len() {
		byte := input.at(i)
		i++
		if byte >= 128 {
			if byte >= 0xc2 && byte <= 0xdf {
				if success_page_safe_get(input, i) & 192 != 128 { break }
				i++
			} else if byte >= 0xe0 && byte <= 0xef {
				second := success_page_safe_get(input, i)
				if !((byte == 0xe0 && second >= 0xa0 && second <= 0xbf)
					|| (byte >= 0xe1 && byte <= 0xec && second >= 0x80 && second <= 0xbf)
					|| (byte == 0xed && second >= 0x80 && second <= 0x9f)
					|| (byte >= 0xee && byte <= 0xef && second >= 0x80 && second <= 0xbf)) {
					break
				}
				i++
				if success_page_safe_get(input, i) & 192 != 128 { break }
				i++
			} else if byte >= 0xf0 && byte <= 0xf4 {
				second := success_page_safe_get(input, i)
				if !((byte == 0xf0 && second >= 0x90 && second <= 0xbf)
					|| (byte >= 0xf1 && byte <= 0xf3 && second >= 0x80 && second <= 0xbf)
					|| (byte == 0xf4 && second >= 0x80 && second <= 0x8f)) {
					break
				}
				i++
				if success_page_safe_get(input, i) & 192 != 128 { break }
				i++
				if success_page_safe_get(input, i) & 192 != 128 { break }
				i++
			} else {
				break
			}
		}
		valid_up_to = i
	}
	return SuccessPageUtf8Chunk{ valid_end: valid_up_to, end: i }
}

fn success_page_safe_get(input &SuccessPageFormBytes, index int) u8 {
	return if index < input.len() { input.at(index) } else { u8(0) }
}

// https://url.spec.whatwg.org/#potentially-strip-trailing-spaces-from-an-opaque-path
fn (mut value Url) strip_trailing_spaces_from_opaque_path() {
	if !value.opaque || value.has_fragment || value.has_query { return }
	mut start := value.path.len
	for start > 0 && value.path[start - 1] == ` ` { start-- }
	value.path = value.path[..start]
}
