module std_io

// Rust io/error.rs doc examples for the native and custom error variants.
fn test_error_retains_native_kind_code_and_custom_message_ownership() {
	$if windows {
		assert Error.from_raw_os_error(10022).kind() == .invalid_input
	} $else {
		assert Error.from_raw_os_error(22).kind() == .invalid_input
	}
	mut message := 'oh no!'
	$if ownership ? {
		message = message.to_owned()
	}
	custom := Error.new(.other, message)
	assert custom.kind() == .other
	assert custom.raw_os_error() == none
	assert custom.msg() == 'oh no!'
	assert custom.msg() == 'oh no!'
	assert custom.debug() == 'Custom { kind: Other, error: "oh no!" }'
	allocation := Error.from_kind(.out_of_memory)
	assert allocation.kind() == .out_of_memory
	assert allocation.raw_os_error() == none
	assert allocation.msg() == 'out of memory'
	assert allocation.debug() == 'Kind(OutOfMemory)'
	nul := Error.from_static_message(.invalid_input, 'nul byte found in provided data')
	assert nul.raw_os_error() == none
	assert nul.debug() == 'Error { kind: InvalidInput, message: "nul byte found in provided data" }'
	assert ErrorKind.not_found.str() == 'entity not found'
	zero := Error.from_raw_os_error(0)
	assert zero.raw_os_error() == ?int(0)
	assert zero.code() == 0
	assert zero.kind() == .uncategorized
	assert zero.msg().ends_with(' (os error 0)')
	unknown := Error.from_raw_os_error(-249346713)
	assert unknown.raw_os_error() == ?int(-249346713)
	assert unknown.kind() == .uncategorized
	assert unknown.msg().ends_with(' (os error -249346713)')
}

// These errors distinguish real syscall failures used by env/process from the
// former catch-all Other representation; messages come from the actual OS.
fn test_native_error_decoder_preserves_filesystem_and_process_failures() {
	$if windows {
		assert Error.from_raw_os_error(2).kind() == .not_found
		assert Error.from_raw_os_error(5).kind() == .permission_denied
		assert Error.from_raw_os_error(267).kind() == .not_a_directory
		assert Error.from_raw_os_error(336).kind() == .is_a_directory
		assert Error.from_raw_os_error(10054).kind() == .connection_reset
	} $else {
		assert Error.from_raw_os_error(2).kind() == .not_found
		assert Error.from_raw_os_error(13).kind() == .permission_denied
		assert Error.from_raw_os_error(20).kind() == .not_a_directory
		assert Error.from_raw_os_error(21).kind() == .is_a_directory
		assert Error.from_raw_os_error(7).kind() == .argument_list_too_long
	}
	missing := Error.from_raw_os_error(2)
	assert missing.msg().len > ' (os error 2)'.len
	assert missing.msg().ends_with(' (os error 2)')
	assert !missing.msg().contains('fixture')
}

// String::from_utf8_lossy documentation and Utf8Chunks invalid-prefix cases.
fn test_native_error_lossy_description_borrows_input_and_keeps_chunk_boundaries() {
	mut valid := 'Hello 🌍'
	$if ownership ? {
		valid = valid.to_owned()
	}
	assert error_utf8_lossy_owned(&valid) == 'Hello 🌍'
	assert error_utf8_lossy_owned(&valid) == 'Hello 🌍'
	assert valid == 'Hello 🌍'
	broken := [u8(0x66), 0x6f, 0x80, 0x6f, 0xe2, 0x82].bytestr()
	assert error_utf8_lossy_owned(&broken) == 'fo�o�'
	surrogate := [u8(0xed), 0xa0, 0x80].bytestr()
	assert error_utf8_lossy_owned(&surrogate) == '���'
}
