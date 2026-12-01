module std_ffi

import std_fmt

// Selected original tests from Rust 1.95.0 alloc/wtf8/tests.rs and
// std/src/{ffi/os_str/tests,sys/os_str/bytes/tests}.rs. The is_known_utf8
// cache is not stored by this V byte owner; its observable as_str result is
// checked instead. No Wtf8 mutation API is claimed by these fixtures.
struct WideCase {
	units   []u16
	bytes   string
	unicode bool
}

fn test_wtf8buf_from_wide() {
	cases := [
		WideCase{ units: []u16{}, bytes: '', unicode: true },
		WideCase{ units: [u16(0x61), 0xe9, 0x20, 0xd83d, 0xdca9], bytes: 'a\xc3\xa9 \xf0\x9f\x92\xa9', unicode: true },
		WideCase{ units: [u16(0x61), 0xe9, 0x20, 0xd83d, 0xd83d, 0xdca9], bytes: 'a\xc3\xa9 \xed\xa0\xbd\xf0\x9f\x92\xa9', unicode: false },
		WideCase{ units: [u16(0xd800)], bytes: '\xed\xa0\x80', unicode: false },
		WideCase{ units: [u16(0xdbff)], bytes: '\xed\xaf\xbf', unicode: false },
		WideCase{ units: [u16(0xdc00)], bytes: '\xed\xb0\x80', unicode: false },
		WideCase{ units: [u16(0xdfff)], bytes: '\xed\xbf\xbf', unicode: false },
	]
	for index in 0 .. cases.len {
		buf := OsString.from_wide(&cases[index].units)
		assert buf.bytes == cases[index].bytes
		assert buf.to_str().present == cases[index].unicode
		// from_wide's source documentation promises a lossless round trip.
		assert buf.encode_wide()! == cases[index].units
	}
}

fn test_wtf8_encode_wide() {
	// Source constructs this exact string with push of a lone lead surrogate,
	// then push_char of the supplementary scalar. Build the same native bytes
	// directly because those mutation APIs are outside this selected surface.
	value := OsString.from(owned_native_fixture('aé \xed\xa0\xbd💩'))
	assert value.encode_wide()! == [u16(0x61), 0xe9, 0x20, 0xd83d, 0xd83d, 0xdca9]
}

fn test_wtf8_as_str() {
	empty := OsString.from(owned_native_fixture(''))
	empty_view := empty.to_str()
	assert empty_view.present
	assert *empty_view.value == ''
	value := OsString.from(owned_native_fixture('aé 💩'))
	view := value.to_str()
	assert view.present
	assert *view.value == 'aé 💩'
	lone := OsString.from(owned_native_fixture('\xed\xa0\x80'))
	assert !lone.to_str().present
}

fn test_wtf8buf_into_string() {
	value := OsString.from(owned_native_fixture('aé 💩'))
	assert value.to_str().present
	assert value.clone().into_string()! == 'aé 💩'
	lone := OsString.from(owned_native_fixture('aé 💩\xed\xa0\x80'))
	assert !lone.to_str().present
	if converted := lone.clone().into_string() {
		assert false, 'a lone surrogate unexpectedly became Unicode: ${converted}'
	} else {
		assert err is IntoStringError
		if err is IntoStringError {
			assert err.value.equals(&lone)
		}
	}
}

fn test_os_str_debug() {
	s := owned_native_fixture("'single quotes'")
	value := OsString.from(s.clone())
	assert value.debug() == std_fmt.debug_string(&s)
}

$if !windows {
	fn test_slice_debug_output() {
		input := OsString.from(owned_native_fixture('\xf0hello,\tworld'))
		expected := '"\\xF0hello,\\tworld"'
		assert input.debug() == expected
	}
}

fn test_native_unicode_debug_and_surrogate_branches() {
	// Source core/str/lossy.rs and core/wtf8.rs both use escape_debug_ext
	// with grapheme extensions escaped and single quotes left literal.
	valid := OsString.from(owned_native_fixture('e\u0301\x00\t\r\n\\"'))
	assert valid.debug() == '"e\\u{301}\\0\\t\\r\\n\\\\\\\""'
	lone := OsString.from(owned_native_fixture('\xed\xa0\x80'))
	$if windows {
		assert lone.debug() == '"\\u{d800}"'
	} $else {
		assert lone.debug() == '"\\xED\\xA0\\x80"'
	}
}

fn test_native_borrows_and_clone_keep_the_original_owner_reusable() {
	owner := OsString.from(owned_native_fixture('aé 💩'))
	for _ in 0 .. 2 {
		view := owner.to_str()
		assert view.present
		assert *view.value == 'aé 💩'
		assert owner.as_os_str().equals(&owner)
		copy := owner.to_os_string()
		assert copy.equals(&owner)
		assert copy.into_string()! == 'aé 💩'
		assert owner.encode_wide()! == [u16(0x61), 0xe9, 0x20, 0xd83d, 0xdca9]
	}
	assert owner.bytes == 'aé 💩'
	wide := [u16(0x30), 0xd83d, 0xdca9, 0xd800, 0x31]
	first := OsString.from_wide_range(&wide, 1, 3)
	second := OsString.from_wide_range(&wide, 3, 4)
	assert first.bytes == '💩'
	assert second.bytes == '\xed\xa0\x80'
	assert wide == [u16(0x30), 0xd83d, 0xdca9, 0xd800, 0x31]
}

fn owned_native_fixture(value string) string {
	$if ownership ? {
		return value.to_owned()
	} $else {
		return value.clone()
	}
}
