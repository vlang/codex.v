module uuid

import os

// Source: uuid 1.20.0 src/fmt.rs::tests. Rust's should_panic runs in a child
// process so V's terminating bounds panic cannot stop the parent assertions.
fn testsuite_begin() {
	match os.getenv('CODEX_UUID_FORMAT_PANIC') {
		'hyphenated' {
			mut buffer := []u8{len: 35}
			Uuid.nil().hyphenated().encode_lower(mut buffer)
			exit(0)
		}
		'simple' {
			mut buffer := []u8{len: 31}
			Uuid.nil().simple().encode_lower(mut buffer)
			exit(0)
		}
		'urn' {
			mut buffer := []u8{len: 44}
			Uuid.nil().urn().encode_lower(mut buffer)
			exit(0)
		}
		'braced' {
			mut buffer := []u8{len: 37}
			Uuid.nil().braced().encode_lower(mut buffer)
			exit(0)
		}
		else {}
	}
}

fn expect_format_bounds_panic(kind &string) {
	mut process := os.new_process(os.executable())
	process.set_environment({
		'CODEX_UUID_FORMAT_PANIC': kind.clone()
	})
	process.set_redirect_stdio()
	process.run()
	process.wait()
	output := process.stderr_slurp()
	assert process.code != 0
	assert output.contains('array.slice') || output.contains('slice bounds')
	process.close()
}

fn test_hyphenated_trailing() {
	mut buf := []u8{len: 100, init: `x`}
	value := Uuid.nil()
	len := value.hyphenated().encode_lower(mut buf).len
	assert len == hyphenated_length
	for byte in buf[len..] {
		assert byte == `x`
	}
}

fn test_hyphenated_ref_trailing() {
	mut buf := []u8{len: 100, init: `x`}
	value := Uuid.nil()
	len := value.as_hyphenated().encode_lower(mut buf).len
	assert len == hyphenated_length
	for byte in buf[len..] {
		assert byte == `x`
	}
}

fn test_hyphenated_too_small() {
	kind := 'hyphenated'
	expect_format_bounds_panic(&kind)
}

fn test_hyphenated_to_inner() {
	value := Uuid.nil().hyphenated()
	assert value.into_uuid() == Uuid.nil()
}

fn test_simple_trailing() {
	mut buf := []u8{len: 100, init: `x`}
	value := Uuid.nil()
	len := value.simple().encode_lower(mut buf).len
	assert len == simple_length
	for byte in buf[len..] {
		assert byte == `x`
	}
}

fn test_simple_ref_trailing() {
	mut buf := []u8{len: 100, init: `x`}
	value := Uuid.nil()
	len := value.as_simple().encode_lower(mut buf).len
	assert len == simple_length
	for byte in buf[len..] {
		assert byte == `x`
	}
}

fn test_simple_too_small() {
	kind := 'simple'
	expect_format_bounds_panic(&kind)
}

fn test_simple_to_inner() {
	value := Uuid.nil().simple()
	assert value.into_uuid() == Uuid.nil()
}

fn test_urn_trailing() {
	mut buf := []u8{len: 100, init: `x`}
	value := Uuid.nil()
	len := value.urn().encode_lower(mut buf).len
	assert len == urn_length
	for byte in buf[len..] {
		assert byte == `x`
	}
}

fn test_urn_ref_trailing() {
	mut buf := []u8{len: 100, init: `x`}
	value := Uuid.nil()
	len := value.as_urn().encode_lower(mut buf).len
	assert len == urn_length
	for byte in buf[len..] {
		assert byte == `x`
	}
}

fn test_urn_too_small() {
	kind := 'urn'
	expect_format_bounds_panic(&kind)
}

fn test_urn_to_inner() {
	value := Uuid.nil().urn()
	assert value.into_uuid() == Uuid.nil()
}

fn test_braced_trailing() {
	mut buf := []u8{len: 100, init: `x`}
	value := Uuid.nil()
	len := value.braced().encode_lower(mut buf).len
	assert len == braced_length
	for byte in buf[len..] {
		assert byte == `x`
	}
}

fn test_braced_ref_trailing() {
	mut buf := []u8{len: 100, init: `x`}
	value := Uuid.nil()
	len := value.as_braced().encode_lower(mut buf).len
	assert len == braced_length
	for byte in buf[len..] {
		assert byte == `x`
	}
}

fn test_braced_too_small() {
	kind := 'braced'
	expect_format_bounds_panic(&kind)
}

fn test_braced_to_inner() {
	value := Uuid.nil().braced()
	assert value.into_uuid() == Uuid.nil()
}

fn test_formatter_encoded_prefix_mutates_caller_buffer() {
	// Source encode_lower/encode_upper doc examples check the written prefix too.
	input := '936DA01f9abd4d9d80c702af85c822a8'
	value := Uuid.parse_str(&input) or { panic(err) }
	mut buf := []u8{len: 40, init: `!`}
	assert value.hyphenated().encode_lower(mut buf) == '936da01f-9abd-4d9d-80c7-02af85c822a8'
	assert buf[..].bytestr() == '936da01f-9abd-4d9d-80c7-02af85c822a8!!!!'
	assert value.hyphenated().encode_upper(mut buf) == '936DA01F-9ABD-4D9D-80C7-02AF85C822A8'
	assert buf[..].bytestr() == '936DA01F-9ABD-4D9D-80C7-02AF85C822A8!!!!'
}
