module shell_environment

// Source doc examples from Rust alloc/src/string.rs::from_utf8_lossy and
// core/src/str/lossy.rs::Utf8Chunk, plus the exact truncated-sequence branch.
fn test_lossy_output_preserves_source_chunk_boundaries() {
	for input in ['', 'hello', '💖'] {
		value := decode_test_output_lossy(&input)
		assert !value.is_owned
		assert *value.as_str() == input
	}
	inputs := ['Hello \xf0\x90\x80World', 'foo\xf1\x80bar', '\xf0\x90\x80', '\xed\xa0\x80', '\xe0\x80\x80',
		'\xf4\x90\x80\x80']
	expected := ['Hello �World', 'foo�bar', '�', '���', '���', '����']
	for index in 0 .. inputs.len {
		value := decode_test_output_lossy(&inputs[index])
		assert value.is_owned
		assert *value.as_str() == expected[index]
	}
}

// Source str::lines documentation: CRLF is a terminator; a bare CR is not.
fn test_output_lines_preserve_rust_terminators() {
	text := 'a\r\nb\rc\n\nlast\r'
	mut lines := TestLines{ source: &text }
	mut result := []string{}
	for {
		line := lines.next() or { break }
		result << line
	}
	assert result == ['a', 'b\rc', '', 'last\r']
}
