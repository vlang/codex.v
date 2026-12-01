module std_fmt

// Direct fixtures for core/fmt/mod.rs::Debug for str and the selected
// core/char/methods.rs::escape_debug_ext dispatch. Unlike JSON, Rust Debug uses
// \0 and \u{hex}, escapes Grapheme_Extend, and keeps single quotes literal.
fn test_debug_string_source_escape_dispatch_and_unicode_boundaries() {
	cases := [
		['', '""'],
		['printable ASCII', '"printable ASCII"'],
		['\x00', '"\\0"'],
		['\t\r\n', '"\\t\\r\\n"'],
		['\\"\'', '"\\\\\\"\'"'],
		['\x01\x08\x1b\x1f\x7f', '"\\u{1}\\u{8}\\u{1b}\\u{1f}\\u{7f}"'],
		[' \u00a0¡\u00ad', '" \\u{a0}¡\\u{ad}"'],
		['x\u0301\uFE0F😀', '"x\\u{301}\\u{fe0f}😀"'],
		['\u200b\u2028\ue000\U0010ffff', '"\\u{200b}\\u{2028}\\u{e000}\\u{10ffff}"'],
		['\u0903\u0902', '"ः\\u{902}"'],
	]
	for index in 0 .. cases.len {
		assert debug_string(&cases[index][0]) == cases[index][1]
	}
}

fn test_debug_string_repeated_heap_borrows_preserve_utf8_owner() {
	mut text := '"prefix"\x00\\\t\n雪\u0301😀\''
	$if ownership ? {
		text = text.to_owned()
	}
	expected := '"\\"prefix\\"\\0\\\\\\t\\n雪\\u{301}😀\'"'
	assert debug_string(&text) == expected
	assert debug_string(&text) == expected
	assert text == '"prefix"\x00\\\t\n雪\u0301😀\''
}
