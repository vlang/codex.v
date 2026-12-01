module std_env

import std_fmt

// Selected original tests from Rust 1.95.0 library/std/tests/env.rs.
fn test_self_exe_path() {
	path := current_exe()!
	// Hard to test this function.
	assert path.as_path().is_absolute()
}

fn test_vars_debug() {
	mut source := vars()
	mut entries := []string{}
	for {
		entry := source.next() or { break }
		entries << '(${std_fmt.debug_string(&entry.name)}, ${std_fmt.debug_string(&entry.value)})'
	}
	assert 'Vars { inner: [${entries.join(', ')}] }' == vars().debug()
}

fn test_vars_os_debug() {
	mut source := vars_os()
	mut entries := []string{}
	for {
		entry := source.next() or { break }
		entries << '(${entry.name.debug()}, ${entry.value.debug()})'
	}
	assert 'VarsOs { inner: [${entries.join(', ')}] }' == vars_os().debug()
}

fn test_snapshot_debug_and_size_hint_do_not_consume_the_owner() {
	mut snapshot := vars_os().into_iter()
	before := snapshot.debug()
	assert snapshot.debug() == before
	low, high := snapshot.size_hint()
	mut consumed := usize(0)
	for {
		entry := snapshot.next() or { break }
		assert entry.name.bytes.len > 0
		consumed++
	}
	$if windows {
		assert low == 0
		assert high == none
	} $else {
		assert low == consumed
		assert high == ?usize(consumed)
	}
	assert snapshot.next() == none
	assert snapshot.debug() == 'VarsOs { inner: [] }'
	remaining_low, remaining_high := snapshot.size_hint()
	assert remaining_low == 0
	$if windows {
		assert remaining_high == none
	} $else {
		assert remaining_high == ?usize(0)
	}
}

fn test_var_os_rejects_embedded_nul() {
	name := owned_environment_fixture('not-a-key\x00trailing')
	assert var_os(&name) == none
	assert var_os(&name) == none
	assert name == 'not-a-key\x00trailing'
}
