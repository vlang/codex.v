module serde_json

// serde_json 1.0.149's Deserializer keeps remaining_depth while Serde 1.0.228's
// TaggedContentVisitor reads each non-tag value through ContentVisitor.
// The V raw-field representation separates those reads, so carry the caller's
// container depth into the existing parser instead of resetting it with from_str.
// This preserves check_recursion! from serde_json/src/de.rs while retaining
// ordered, duplicate-preserving raw fields.
pub fn deserialize_content_at_depth(text &string, parent_depth int) !Value {
	mut parser := Parser{ text: text, depth: parent_depth, content: true, slice_input: true }
	value := parser.parse_value()!
	parser.skip_space()
	if parser.position != text.len { return parser.peek_fail(.trailing_characters) }
	return value
}

// ValueVisitor recognizes arbitrary-precision Number and RawValue maps while
// retaining the enclosing JSON container's remaining recursion budget.
pub fn deserialize_value_at_depth(text &string, parent_depth int) !Value {
	mut parser := Parser{ text: text, depth: parent_depth, slice_input: true }
	value := parser.parse_value()!
	parser.skip_space()
	if parser.position != text.len { return parser.peek_fail(.trailing_characters) }
	return value
}
