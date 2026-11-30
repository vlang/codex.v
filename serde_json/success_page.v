module serde_json

// serde_json 1.0.149 de.rs::from_slice::<Value> uses SliceRead. Unlike StrRead,
// it validates UTF-8 only after decoding each string, so an invalid hex escape
// retains its own syntax error and a raw invalid string reports its end position.
pub fn from_slice(bytes &[]u8) !Value {
	// V keeps byte vectors and strings distinct. This local owner supplies the
	// source byte reader's borrowed input for the duration of deserialization.
	text := bytes.bytestr()
	mut parser := Parser{ text: &text, slice_input: true }
	value := parser.parse_value()!
	parser.skip_space()
	if parser.position != text.len { return parser.peek_fail(.trailing_characters) }
	return value
}
