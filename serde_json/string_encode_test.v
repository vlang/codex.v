module serde_json

fn test_string_encoder_all_ascii_controls_and_raw_unicode() {
	// Exercise the complete ESCAPE table's control range, including embedded
	// NUL, plus unescaped slash, DEL and multibyte UTF-8 beside escaped bytes.
	mut bytes := []u8{}
	for byte in 0 .. 32 {
		bytes << u8(byte)
	}
	input := bytes.bytestr() + '/\x7fΣ\n😀\t\u2028\u2029'
	expected := '"\\u0000\\u0001\\u0002\\u0003\\u0004\\u0005\\u0006\\u0007\\b\\t\\n\\u000b\\f\\r\\u000e\\u000f\\u0010\\u0011\\u0012\\u0013\\u0014\\u0015\\u0016\\u0017\\u0018\\u0019\\u001a\\u001b\\u001c\\u001d\\u001e\\u001f/\x7fΣ\\n😀\\t\u2028\u2029"'
	assert quote_string(&input) == expected
	assert quote_string(&input) == expected
	assert input.len > 32
}

fn test_escaped_strings_append_to_the_same_writer_and_borrow_input() {
	mut input := 'first"Σ\\last\n'
	$if ownership ? {
		input = input.to_owned()
	}
	mut output := []u8{cap: 128}
	output << u8(`[`)
	write_escaped_string(mut output, &input)
	output << u8(`,`)
	write_escaped_string(mut output, &input)
	output << u8(`]`)
	assert output.bytestr() == '["first\\\"Σ\\\\last\\n","first\\\"Σ\\\\last\\n"]'
	assert quote_string(&input) == '"first\\\"Σ\\\\last\\n"'
	assert input == 'first"Σ\\last\n'
}
