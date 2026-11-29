module serde_json

import encoding.utf8

// serde_json 1.0.149 de.rs::from_slice::<Value> uses SliceRead, whose string
// parser rejects invalid UTF-8. V strings can contain arbitrary bytes, so check
// the borrowed byte input before delegating to the existing Value parser.
// Error positions and wording still follow that existing parser's boundary.
pub fn from_slice(bytes &[]u8) !Value {
	if bytes.len > 0 && !utf8.validate(bytes.data, bytes.len) {
		return error('invalid unicode code point')
	}
	// V keeps byte vectors and strings distinct; this conversion creates the
	// local string owner required by the existing borrowed from_str parser.
	text := bytes.bytestr()
	return from_str(&text)
}
