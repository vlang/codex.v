module codex_utils_absolute_path

import io.util
import os
import std_path

fn test_absolute_path_borrowed_operations_preserve_heap_owners() {
	mut base_text := '/tmp/codex-absolute-owned'
	mut input := 'nested/../file.txt'
	$if ownership ? {
		base_text = '/tmp/codex-absolute-owned'.to_owned()
		input = 'nested/../file.txt'.to_owned()
	}
	base_native := test_path_buf(&base_text)
	base := base_native.as_path()
	input_view := std_path.Path.new(&input)
	first := AbsolutePathBuf.resolve_path_against_base(&input_view, &base)
	second := AbsolutePathBuf.resolve_path_against_base(&input_view, &base)
	assert first.equals(&second)
	assert first.file_name() == ?string('file.txt')
	assert first.file_name() == ?string('file.txt')
	assert first.parent() == second.parent()
	assert first.starts_with(&base)
	assert first.starts_with(&base)
	assert first.display() == second.display()
	assert first.to_string_lossy() == second.to_string_lossy()
	mut ancestors := first.ancestors()
	assert (ancestors.next() or { panic('missing first ancestor') }).equals(&first)
	copy := first.clone()
	owned := copy.into_path_buf()
	first_view := first.as_path()
	assert owned.as_path().equals(&first_view)
	assert first.equals(&second)
	assert input == 'nested/../file.txt'
	assert base_text == '/tmp/codex-absolute-owned'
	assert base.to_path_buf() == base_native.as_path().to_path_buf()
}

fn test_from_absolute_path_resolves_relative_input_and_checked_rejects_it() {
	input := 'folder/../file'
	resolved := from_absolute_path(&input) or { panic(err) }
	cwd := AbsolutePathBuf.current_dir() or { panic(err) }
	leaf := 'file'
	expected := cwd.join(&leaf)
	assert resolved.equals(&expected)
	from_absolute_path_checked(&input) or { return }
	assert false, 'checked constructor must reject relative paths'
}

fn thread_guard_roundtrip(base string, ready chan bool, proceed chan bool, result chan string) {
	view := std_path.Path.new(&base)
	mut guard := AbsolutePathBufGuard.new(&view)
	defer { guard.close() }
	ready <- true
	_ := <-proceed
	text := '"child"'
	path := AbsolutePathBuf.deserialize_json(&text) or { panic(err) }
	result <- path.path.clone()
}

fn test_deserialization_bases_are_thread_local_and_clear_after_guards() {
	one := '/tmp/codex-guard-one'
	two := '/tmp/codex-guard-two'
	one_native := test_path_buf(&one)
	two_native := test_path_buf(&two)
	one_bytes := one_native.as_path().to_path_buf()
	two_bytes := two_native.as_path().to_path_buf()
	ready := chan bool{cap: 2}
	proceed := chan bool{cap: 2}
	result := chan string{cap: 2}
	first := spawn thread_guard_roundtrip(one_bytes.clone(), ready, proceed, result)
	second := spawn thread_guard_roundtrip(two_bytes.clone(), ready, proceed, result)
	_ := <-ready
	_ := <-ready
	text := '"child"'
	if _ := AbsolutePathBuf.deserialize_json(&text) {
		assert false, 'worker guard escaped its thread'
	}
	proceed <- true
	proceed <- true
	first.wait()
	second.wait()
	a := <-result
	b := <-result
	expected_one := os.join_path(one_bytes, 'child')
	expected_two := os.join_path(two_bytes, 'child')
	assert (a == expected_one && b == expected_two) || (a == expected_two && b == expected_one)
	ready.close()
	proceed.close()
	result.close()
}

fn test_nested_base_guard_clears_instead_of_restoring_and_home_restores_after_error() {
	base_text := '/tmp/codex-base-guard'
	base_native := test_path_buf(&base_text)
	view := base_native.as_path()
	mut outer := AbsolutePathBufGuard.new(&view)
	defer { outer.close() }
	mut inner := AbsolutePathBufGuard.new(&view)
	inner.close()
	text := '"child"'
	if _ := AbsolutePathBuf.deserialize_json(&text) {
		assert false, 'Rust nested base guards clear the base'
	}
	before := absolute_path_home()
	AbsolutePathBufGuard.with_home_directory_result[string](&view, fn () !string {
		return error('operation failed')
	}) or {
		assert err.msg() == 'operation failed'
		assert absolute_path_home() == before
		return
	}
	assert false, 'operation error must propagate'
}

fn test_native_path_predicates_follow_symlinks_and_reject_nonregular_files() {
	directory := util.temp_dir(pattern: 'codex-absolute-type-') or { panic(err) }
	defer { os.rmdir_all(directory) or {} }
	file := os.join_path(directory, 'file')
	os.write_file(file, 'data') or { panic(err) }
	dir_path := from_absolute_path(&directory) or { panic(err) }
	file_path := from_absolute_path(&file) or { panic(err) }
	assert dir_path.is_dir()
	assert !dir_path.is_file()
	assert file_path.is_file()
	assert !file_path.is_dir()
	assert file_path.canonicalize() or { panic(err) } == file_path.canonicalize() or { panic(err) }
	$if !windows {
		link := os.join_path(directory, 'link')
		os.symlink(file, link) or { panic(err) }
		link_path := from_absolute_path(&link) or { panic(err) }
		assert link_path.is_file()
		assert link_path.as_path().symlink_metadata_is_symlink() or { panic(err) }
		device := '/dev/null'
		device_path := from_absolute_path(&device) or { panic(err) }
		assert !device_path.is_file()
	}
	assert file_path.file_name() == ?string('file')
}
