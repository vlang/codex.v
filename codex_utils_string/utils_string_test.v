module codex_utils_string

fn test_find_uuids_finds_multiple() {
	input := 'x 00112233-4455-6677-8899-aabbccddeeff-k y 12345678-90ab-cdef-0123-456789abcdef'
	assert find_uuids(&input) == [
		'00112233-4455-6677-8899-aabbccddeeff',
		'12345678-90ab-cdef-0123-456789abcdef',
	]
}

fn test_find_uuids_ignores_invalid() {
	input := 'not-a-uuid-1234-5678-9abc-def0-123456789abc'
	assert find_uuids(&input) == []string{}
}

fn test_find_uuids_handles_non_ascii_without_overlap() {
	input := '🙂 55e5d6f7-8a7f-4d2a-8d88-123456789012abc'
	assert find_uuids(&input) == ['55e5d6f7-8a7f-4d2a-8d88-123456789012']
}

fn test_sanitize_metric_tag_value_trims_and_fills_unspecified() {
	msg := '///'
	assert sanitize_metric_tag_value(&msg) == 'unspecified'
}

fn test_sanitize_metric_tag_value_replaces_invalid_chars() {
	msg := 'bad value!'
	assert sanitize_metric_tag_value(&msg) == 'bad_value'
}

fn test_normalize_markdown_hash_location_suffix_converts_single_location() {
	suffix := '#L74C3'
	assert normalize_markdown_hash_location_suffix(&suffix) or { panic('expected location') } == ':74:3'
}

fn test_normalize_markdown_hash_location_suffix_converts_ranges() {
	suffix := '#L74C3-L76C9'
	assert normalize_markdown_hash_location_suffix(&suffix) or { panic('expected range') } == ':74:3-76:9'
}

fn test_take_bytes_at_char_boundary_checks_each_utf8_width() {
	input := 'aé東😀z'
	expected := ['', 'a', 'a', 'aé', 'aé', 'aé', 'aé東', 'aé東', 'aé東', 'aé東', 'aé東😀',
		'aé東😀z', 'aé東😀z']
	for index in 0 .. expected.len {
		assert take_bytes_at_char_boundary(&input, usize(index)) == expected[index]
	}
	assert take_bytes_at_char_boundary(&input, ~usize(0)) == input
}

fn test_metric_tag_replaces_each_scalar_and_caps_ascii_bytes() {
	input := '__café 東京 😀 /a.b-c_d!__'
	assert sanitize_metric_tag_value(&input) == 'caf_______/a.b-c_d'
	long_input := 'a'.repeat(255) + 'é' + 'tail'
	expected := 'a'.repeat(255) + '_'
	assert sanitize_metric_tag_value(&long_input) == expected
	for empty in ['', '_-./_', '東京😀'] {
		assert sanitize_metric_tag_value(&empty) == 'unspecified'
	}
}

fn test_markdown_location_preserves_source_permissive_grammar() {
	for suffix in ['L1', '#1', '#L1-2', '#L1-'] {
		assert normalize_markdown_hash_location_suffix(&suffix) == none
	}
	empty := '#LC'
	assert normalize_markdown_hash_location_suffix(&empty) or { panic('expected empty fields') } == '::'
	repeated := '#LoneCtwoCthree-Lfour'
	assert normalize_markdown_hash_location_suffix(&repeated) or { panic('expected literal fields') } == ':one:twoCthree-four'
}

fn test_borrowed_string_apis_leave_heap_owners_reusable() {
	$if ownership ? {
		input := 'aé東😀z'.to_owned()
		uuid := 'AABBCCDD-1234-5678-90AB-CDEF01234567'.to_owned()
		tag := ' hello😀world '.to_owned()
		suffix := '#L1C2-L3C4'.to_owned()
		for _ in 0 .. 3 {
			assert take_bytes_at_char_boundary(&input, 6) == 'aé東'
			assert find_uuids(&uuid) == ['AABBCCDD-1234-5678-90AB-CDEF01234567']
			assert sanitize_metric_tag_value(&tag) == 'hello_world'
			assert normalize_markdown_hash_location_suffix(&suffix) or { panic('expected location') } == ':1:2-3:4'
		}
		assert input == 'aé東😀z'
		assert uuid == 'AABBCCDD-1234-5678-90AB-CDEF01234567'
		assert tag == ' hello😀world '
		assert suffix == '#L1C2-L3C4'
	}
}
