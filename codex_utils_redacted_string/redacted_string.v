module codex_utils_redacted_string

import serde_json

// Translated from utils/redacted-string/src/lib.rs at Codex
// 8e694e955ae02ca737230a5468c55d5847074072.

// A string whose `Debug` output is redacted.
// The source's JsonSchema derive describes the transparent String field; the
// schemars generator itself is not translated here.
pub struct RedactedString {
mut:
	value string
}

pub fn (value RedactedString) into_inner() string {
	return value.value
}

// Rust's Deref target is String, so V can retain the shared string reference.
pub fn (value &RedactedString) deref() &string {
	return &value.value
}

// The receiver is a mutable borrow. V requires unsafe at the use site to write
// through the returned reference; it does not encode Rust's borrow lifetimes.
pub fn (mut value RedactedString) deref_mut() &string {
	return &value.value
}

pub fn RedactedString.from_string(value string) RedactedString {
	return RedactedString{ value: value }
}

pub fn RedactedString.from_str(value &string) RedactedString {
	return RedactedString{ value: value.clone() }
}

pub fn (value &RedactedString) debug_fmt[F](mut formatter F) ! {
	redacted := '<redacted>'
	formatter.write_str(&redacted)!
}

// V uses str() for interpolated and nested debug output. Preserve the source's
// Debug redaction there too; this does not introduce Rust's Display trait.
pub fn (value &RedactedString) str() string {
	return '<redacted>'
}

// Explicit runtime equivalents of the source's Clone, Default (the empty
// initializer), PartialEq/Eq and transparent Deserialize/Serialize derives.
pub fn (value &RedactedString) clone() RedactedString {
	return RedactedString{ value: value.value.clone() }
}

pub fn (value &RedactedString) == (other &RedactedString) bool {
	return value.value == other.value
}

pub fn RedactedString.deserialize_json(text &string) !RedactedString {
	// Reuse the existing JSON adapter. Its full-input validation and diagnostics
	// precede typed visitation; this does not translate Serde's streaming parser.
	value := serde_json.raw_json_value(text)!
	return RedactedString{ value: value.string_owned()! }
}

pub fn (value &RedactedString) serialize_json() !string {
	return serde_json.quote_string(&value.value)
}

// V json2's custom encoder hook uses the same transparent representation.
pub fn (value &RedactedString) to_json() string {
	return value.serialize_json() or { panic(err) }
}
