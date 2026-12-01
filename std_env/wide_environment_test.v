module std_env

// Direct fixtures for sys/env/windows.rs::EnvIterator::next, executable on
// Unix as well. The real Windows snapshot uses this same iterator.
fn test_wide_environment_keeps_leading_equals_and_skips_malformed_entries() {
	wide := [u16(`b`), `a`, `d`, 0, `=`, `C`, `:`, `=`, `C`, `:`, `\\`, `x`, 0, `K`, `=`, 0, `N`,
		`=`, 0xd800, 0, 0]
	mut cursor := WideEnvironmentCursor{}
	drive := next_wide_environment(&wide, mut cursor) or { panic('missing leading-equals name') }
	assert drive.name.bytes == '=C:'
	assert drive.value.bytes == 'C:\\x'
	empty := next_wide_environment(&wide, mut cursor) or { panic('missing empty value') }
	assert empty.name.bytes == 'K'
	assert empty.value.bytes == ''
	lone := next_wide_environment(&wide, mut cursor) or { panic('missing native surrogate') }
	assert lone.name.bytes == 'N'
	assert lone.value.bytes == '\xed\xa0\x80'
	assert !lone.value.to_str().present
	assert next_wide_environment(&wide, mut cursor) == none
	assert next_wide_environment(&wide, mut cursor) == none
	assert wide[0] == u16(`b`)
}
