module std_path

import json2
import std_ffi

struct ComponentCase {
	input      string
	components []string
}

struct CompareCase {
	left    string
	right   string
	equal   bool
	windows bool
}

struct PathSourceCases {
	unix    []ComponentCase
	windows []ComponentCase
	compare []CompareCase
}

fn source_cases() PathSourceCases {
	return json2.decode[PathSourceCases]($embed_file('fixtures/path_source_cases.json').to_string()) or { panic(err) }
}

// library/std/tests/path.rs::t! maps Component::as_os_str to owned strings.
// The selected fixture projection keeps all forward/reverse iterator assertions;
// unrelated parent, extension, hashing, starts_with, and ordering APIs are not
// claimed as completed by this selected Components/PartialEq translation.
fn component_strings(path &Path, has_prefixes bool, reverse bool) []string {
	mut iterator := new_components(path, has_prefixes)
	mut result := []string{}
	for {
		component := if reverse { iterator.next_back() } else { iterator.next() } or { break }
		result << match component.kind {
			.root {
				if has_prefixes { '\\' } else { '/' }
			}
			.cur_dir { '.' }
			.parent_dir { '..' }
			.prefix, .normal { (*path.source)[component.start..component.end].clone() }
		}
	}
	assert iterator.next() == none
	assert iterator.next_back() == none
	return result
}

fn test_source_unix_component_iteration_cases() {
	cases := source_cases()
	for index in 0 .. cases.unix.len {
		pair := &cases.unix[index]
		path := Path.new(&pair.input)
		assert component_strings(&path, false, false) == pair.components, pair.input
		assert component_strings(&path, false, true) == pair.components.reverse(), pair.input
	}
}

fn test_source_windows_component_iteration_cases() {
	cases := source_cases()
	for index in 0 .. cases.windows.len {
		pair := &cases.windows[index]
		path := Path.new(&pair.input)
		assert component_strings(&path, true, false) == pair.components, pair.input
		assert component_strings(&path, true, true) == pair.components.reverse(), pair.input
	}
}

fn test_source_path_compare_equality_assertions() {
	cases := source_cases()
	for index in 0 .. cases.compare.len {
		pair := &cases.compare[index]
		left := Path.new(&pair.left)
		right := Path.new(&pair.right)
		for has_prefixes in [false, true] {
			if pair.windows && !has_prefixes { continue }
			a := new_components(&left, has_prefixes)
			b := new_components(&right, has_prefixes)
			assert a.equals(&b) == pair.equal, '${pair.left} / ${pair.right}'
			assert b.equals(&a) == pair.equal
		}
		if !pair.windows || native_has_prefixes() {
			assert left.equals(&right) == pair.equal
			a := PathBuf.from(pair.left.clone())
			b := PathBuf.from(pair.right.clone())
			assert a.equals(&b) == pair.equal
		}
	}
}

fn test_windows_prefix_normalization_and_disk_relative_curdir_follow_source() {
	pairs := [
		[r'C:.', r'C:'],
		[r'C:./a', r'c:a'],
		[r'\\?\C:/foo/bar', r'\\?\c:\foo/bar'],
		[r'\\?\UNC/server\share', r'\\?\UNC\server\share'],
		[r'\\server\share', '//server/share/'],
		[r'\\.\COM42', '//./COM42/'],
	]
	for index in 0 .. pairs.len {
		left := Path.new(&pairs[index][0])
		right := Path.new(&pairs[index][1])
		a := new_components(&left, true)
		b := new_components(&right, true)
		assert a.equals(&b), '${pairs[index][0]} / ${pairs[index][1]}'
		assert b.equals(&a)
	}
	// Verbatim prefixes retain '.' components and accept only backslash
	// separators in their bodies. Physical roots still accept either slash.
	a_text := r'\\?\C:\a\.\b'
	b_text := r'\\?\C:\a\b'
	a_path := Path.new(&a_text)
	b_path := Path.new(&b_text)
	a := new_components(&a_path, true)
	b := new_components(&b_path, true)
	assert !a.equals(&b)
	disk := r'C:./a'
	disk_path := Path.new(&disk)
	assert component_strings(&disk_path, true, false) == ['C:', 'a']
}

fn test_double_ended_components_and_borrowed_subpaths_keep_source_offsets() {
	text := 'prefix:/a//./b/../tail:suffix'
	start := 7
	end := text.len - 7
	path := Path{ source: &text, start: start, end: end }
	mut iterator := new_components(&path, false)
	assert iterator.next() or { panic('root') }.kind == .root
	last := iterator.next_back() or { panic('tail') }
	assert text[last.start..last.end] == 'tail'
	a := iterator.next() or { panic('a') }
	assert text[a.start..a.end] == 'a'
	parent := iterator.next_back() or { panic('parent') }
	assert parent.kind == .parent_dir
	remaining := 'b'
	remaining_path := Path.new(&remaining)
	expected := new_components(&remaining_path, false)
	assert iterator.equals(&expected)
	assert expected.equals(&iterator)
	b := iterator.next() or { panic('b') }
	assert text[b.start..b.end] == 'b'
	assert iterator.next_back() == none
	assert iterator.next() == none
	assert text == 'prefix:/a//./b/../tail:suffix'
}

fn path_heap_text(value string) string {
	$if ownership ? {
		return value.to_owned()
	}
	return value.clone()
}

fn test_pathbuf_native_owners_move_clone_borrow_and_serialize_without_normalizing() ! {
	native := std_ffi.OsString.from(path_heap_text('a//./b/'))
	storage := native.bytes.str
	owner := PathBuf.from_os_string(native)
	assert owner.bytes.str == storage
	for _ in 0 .. 2 {
		cloned := owner.clone()
		assert cloned.bytes.str != owner.bytes.str
		assert cloned.equals(&owner)
		assert owner.equals(&cloned)
		view := owner.as_path()
		assert view.source == &owner.bytes
		normalized_text := 'a/b'
		normalized := Path.new(&normalized_text)
		assert view.equals(&normalized)
		assert owner.serialize_json()! == '"a//./b/"'
		assert cloned.serialize_json()! == '"a//./b/"'
	}
	assert owner.bytes == 'a//./b/'
	nul := PathBuf.from(path_heap_text('a\x00b'))
	assert nul.serialize_json()! == '"a\\u0000b"'
}

fn test_invalid_unix_bytes_and_windows_wtf8_remain_native_and_fail_json() ! {
	$if !windows {
		unix_native := std_ffi.OsString.from_vec([u8(`a`), `/`, 255, `/`, `b`])
		unix_storage := unix_native.bytes.str
		unix_path := PathBuf.from_os_string(unix_native)
		assert unix_path.bytes.str == unix_storage
		for _ in 0 .. 2 {
			cloned := unix_path.clone()
			assert cloned.equals(&unix_path)
			assert cloned.bytes.bytes() == [u8(`a`), `/`, 255, `/`, `b`]
			if _ := unix_path.serialize_json() {
				assert false
			} else {
				assert err.msg() == 'path contains invalid UTF-8 characters'
			}
		}
	}
	units := [u16(`C`), `:`, `\\`, 0xd800, `\\`, 0xdc00]
	native := std_ffi.OsString.from_wide(&units)
	storage := native.bytes.str
	path := PathBuf.from_os_string(native)
	assert path.bytes.str == storage
	assert path.bytes.bytes() == [u8(`C`), `:`, `\\`, 0xed, 0xa0, 0x80, `\\`, 0xed, 0xb0, 0x80]
	for _ in 0 .. 2 {
		cloned := path.clone()
		original_view := path.as_path()
		cloned_view := cloned.as_path()
		a := new_components(&original_view, true)
		b := new_components(&cloned_view, true)
		assert a.equals(&b)
		assert cloned.equals(&path)
		if _ := path.serialize_json() {
			assert false
		} else {
			assert err.msg() == 'path contains invalid UTF-8 characters'
		}
	}
	// A valid UTF-16 surrogate pair becomes Unicode and can serialize normally.
	valid := [u16(0xd83d), 0xde00]
	unicode_path := PathBuf.from_os_string(std_ffi.OsString.from_wide(&valid))
	assert unicode_path.serialize_json()! == '"😀"'
}
