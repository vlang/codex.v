module serde_json

// serde_json 1.0.149's Deserializer keeps remaining_depth while Serde 1.0.228's
// TaggedContentVisitor reads each non-tag value through ContentVisitor.
// The V raw-field representation separates those reads, so carry the caller's
// container depth into the existing parser instead of resetting it with from_str.
// This preserves check_recursion! from serde_json/src/de.rs without changing
// the shared parser or replacing the ordered, duplicate-preserving raw fields.
pub fn deserialize_content_at_depth(text &string, parent_depth int) !Value {
	mut parser := Parser{ text: text, depth: parent_depth }
	value := parser.parse_value()!
	parser.skip_space()
	if parser.position != text.len { return error('trailing characters') }
	return value
}
