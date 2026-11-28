module http

// STUB: http::Method preserves both standard and extension method tokens.
pub struct Method {
	value string
}

// STUB: http::Method::GET, the default method.
pub const method_get = Method{ value: 'GET' }

// STUB: http::Method::POST.
pub const method_post = Method{ value: 'POST' }

// STUB: http::Method::from_bytes validates an HTTP token before owning it.
pub fn Method.from_bytes(value &[]u8) !Method {
	if value.len == 0 {
		return error('invalid HTTP method')
	}
	for ch in *value {
		if !((ch >= `0` && ch <= `9`) || (ch >= `a` && ch <= `z`) || (ch >= `A` && ch <= `Z`) || ch in [
			u8(`!`),
			`#`,
			`$`,
			`%`,
			`&`,
			`'`,
			`*`,
			`+`,
			`-`,
			`.`,
			`^`,
			`_`,
			u8(96),
			`|`,
			`~`,
		]) {
			return error('invalid HTTP method')
		}
	}
	return Method{ value: value.bytestr() }
}

// STUB: http::Method::clone owns extension tokens as required by Rust Clone.
pub fn (method &Method) clone() Method {
	return Method{ value: method.value.clone() }
}

// STUB: Method::as_str returns an owned V string because V lacks a borrowed str.
pub fn (method &Method) as_str() string {
	return method.value.clone()
}

// STUB: HeaderMap::new constructs an empty header collection.
pub fn HeaderMap.new() HeaderMap {
	return HeaderMap{}
}

// STUB: HeaderMap::contains_key compares ASCII header names without case.
pub fn (headers &HeaderMap) contains_key(name &string) bool {
	for key, _ in headers.values {
		if key.to_lower() == name.to_lower() {
			return true
		}
	}
	return false
}

// STUB: Option<&HeaderValue> safely borrows the existing string-valued HeaderMap
// adapter. V's borrowed wrapper avoids moving a header out of the collection.
pub struct BorrowedHeaderValue {
pub:
	has_value bool
	value     &string = unsafe { nil }
}

// STUB: HeaderMap::get borrows the first matching entry without allocating it.
pub fn (headers &HeaderMap) get(name &string) BorrowedHeaderValue {
	for key, _ in headers.values {
		if key.to_lower() == name.to_lower() {
			return BorrowedHeaderValue{ has_value: true, value: unsafe { &headers.values[key] } }
		}
	}
	return BorrowedHeaderValue{}
}

// STUB: HeaderValue::to_str validates visible ASCII before returning an owned V
// string; its allocation adapts Rust's borrowed str result without changing errors.
pub fn (value &HeaderValue) to_str() !string {
	return header_text(&value.value)
}

// STUB: the borrowed HeaderMap entry exposes the same HeaderValue::to_str call.
pub fn (value BorrowedHeaderValue) to_str() !string {
	if !value.has_value {
		return error('missing HTTP header')
	}
	return header_text(value.value)
}

// STUB: HeaderValue::to_str's visible-ASCII validation, including horizontal tab.
fn header_text(value &string) !string {
	for ch in *value {
		if ch != `\t` && (ch < 32 || ch >= 127) {
			return error('failed to convert header to a str')
		}
	}
	return value.clone()
}

// STUB: HeaderMap::insert consumes the value and replaces all prior values under
// a case-insensitive name. The existing adapter stores a single value per name.
pub fn (mut headers HeaderMap) insert(name &string, value HeaderValue) ?HeaderValue {
	mut prior := ?HeaderValue(none)
	mut old_keys := []string{}
	for key, _ in headers.values {
		if key.to_lower() == name.to_lower() {
			if prior == none {
				prior = HeaderValue{ value: headers.values[key].clone() }
			}
			old_keys << key.clone()
		}
	}
	for key in old_keys {
		headers.values.delete(key)
	}
	headers.values[name.to_lower()] = value.value
	return prior
}

// STUB: HeaderMap's content equality ignores normalized header-name spelling.
pub fn (left &HeaderMap) equals(right &HeaderMap) bool {
	if left.values.len != right.values.len || left.unavailable_reason != right.unavailable_reason {
		return false
	}
	for key, value in left.values {
		other := right.get(&key)
		if !other.has_value || value != *other.value {
			return false
		}
	}
	return true
}
