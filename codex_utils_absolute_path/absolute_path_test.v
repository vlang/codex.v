module codex_utils_absolute_path

import dirs
import dunce
import os
import io.util
import serde_json
import std_io
import std_path

fn absolute_test_directory() string {
	return util.temp_dir(pattern: 'codex-absolute-path-') or { panic(err) }
}

fn assert_absolute_equals(path &AbsolutePathBuf, expected &string) {
	actual := path.as_path()
	view := std_path.Path.new(expected)
	assert actual.equals(&view), '${path.display()} != ${*expected}'
}

fn test_create_with_absolute_path_ignores_base_path() {
	base := absolute_test_directory()
	defer { os.rmdir_all(base) or {} }
	absolute_dir := absolute_test_directory()
	defer { os.rmdir_all(absolute_dir) or {} }
	absolute := os.join_path(absolute_dir, 'file.txt')
	resolved := resolve_path_against_base(&absolute, &base)
	assert_absolute_equals(&resolved, &absolute)
}

fn test_from_absolute_path_does_not_read_current_dir_when_path_is_absolute() {
	$if !windows {
		if os.getenv('CODEX_ABSOLUTE_PATH_REMOVED_CWD_CHILD') != '' { return }
		// V's test runner has no #[ignore] child selector. A subprocess runs the
		// same entry, with the source child environment gate preventing recursion.
		mut process := os.new_process(os.executable())
		mut environment := os.environ()
		environment['CODEX_ABSOLUTE_PATH_REMOVED_CWD_CHILD'] = '1'
		process.set_environment(environment)
		process.run()
		process.wait()
		assert process.code == 0
		process.close()
	}
}

fn test_from_absolute_path_with_removed_current_dir_child() {
	$if !windows {
		if os.getenv('CODEX_ABSOLUTE_PATH_REMOVED_CWD_CHILD') == '' { return }
		original := std_path.current_dir() or { panic(err) }
		original_bytes := original.as_path().to_path_buf()
		temporary := absolute_test_directory()
		os.chdir(temporary.clone()) or { panic(err) }
		defer { os.chdir(original_bytes) or { panic(err) } }
		os.rmdir(temporary) or { panic(err) }
		if _ := std_path.current_dir() {
			assert false, 'current dir should be unavailable'
		}
		input := '/tmp/codex/../codex-home/plugins/cache'
		native := test_path_buf(&input)
		view := native.as_path()
		path := AbsolutePathBuf.from_absolute_path(&view) or { panic(err) }
		expected := '/tmp/codex-home/plugins/cache'
		assert_absolute_equals(&path, &expected)
	}
}

fn test_from_absolute_path_checked_rejects_relative_path() {
	input := 'relative/path'
	from_absolute_path_checked(&input) or {
		assert err is std_io.Error
		if err is std_io.Error {
			assert err.kind() == .invalid_input
		}
		return
	}
	assert false, 'relative path should fail'
}

struct WindowsDeviceCase {
	input    string
	expected string
}

fn test_normalize_windows_device_path_strips_supported_verbatim_prefixes() {
	cases := [
		WindowsDeviceCase{r'\\?\D:\c\x\worktrees\2508\swift-base', r'D:\c\x\worktrees\2508\swift-base'},
		WindowsDeviceCase{r'\\.\D:\c\x\worktrees\2508\swift-base', r'D:\c\x\worktrees\2508\swift-base'},
		WindowsDeviceCase{r'\\?\UNC\server\share\workspace', r'\\server\share\workspace'},
		WindowsDeviceCase{r'\\.\UNC\server\share\workspace', r'\\server\share\workspace'},
	]
	for index in 0 .. cases.len {
		entry := &cases[index]
		assert normalize_windows_device_path(&entry.input) == ?string(entry.expected)
	}
	unsupported := r'\\?\GLOBALROOT\Device'
	assert normalize_windows_device_path(&unsupported) == none
}

fn test_from_absolute_path_strips_windows_verbatim_prefix() {
	$if windows {
		input := r'\\?\D:\c\x\worktrees\2508\swift-base'
		path := from_absolute_path_checked(&input) or { panic(err) }
		expected := r'D:\c\x\worktrees\2508\swift-base'
		assert_absolute_equals(&path, &expected)
	}
}

fn test_relative_path_is_resolved_against_base_path() {
	base := absolute_test_directory()
	defer { os.rmdir_all(base) or {} }
	input := 'file.txt'
	path := resolve_path_against_base(&input, &base)
	expected := os.join_path(base, 'file.txt')
	assert_absolute_equals(&path, &expected)
}

fn test_relative_path_dots_are_normalized_against_base_path() {
	base := absolute_test_directory()
	defer { os.rmdir_all(base) or {} }
	input := './nested/../file.txt'
	path := resolve_path_against_base(&input, &base)
	expected := os.join_path(base, 'file.txt')
	assert_absolute_equals(&path, &expected)
}

fn test_canonicalize_returns_absolute_path_buf() {
	base := absolute_test_directory()
	defer { os.rmdir_all(base) or {} }
	os.mkdir(os.join_path(base, 'one')) or { panic(err) }
	os.mkdir(os.join_path(base, 'two')) or { panic(err) }
	expected := os.join_path(base, 'two', 'file.txt')
	os.write_file(expected, '') or { panic(err) }
	input := os.join_path(base, 'one/../two/./file.txt')
	path := from_absolute_path(&input) or { panic(err) }
	canonical := path.canonicalize() or { panic(err) }
	view := std_path.Path.new(&expected)
	expected_canonical := dunce.canonicalize(&view) or { panic(err) }
	actual := canonical.to_path_buf()
	assert actual.equals(&expected_canonical)
}

fn test_canonicalize_returns_error_for_missing_path() {
	base := absolute_test_directory()
	defer { os.rmdir_all(base) or {} }
	missing := os.join_path(base, 'missing.txt')
	path := from_absolute_path(&missing) or { panic(err) }
	path.canonicalize() or { return }
	assert false, 'missing path must fail canonicalization'
}

fn test_ancestors_returns_absolute_path_bufs() {
	input := '/tmp/one/two'
	native := test_path_buf(&input)
	view := native.as_path()
	path := AbsolutePathBuf.from_absolute_path_checked(&view) or { panic(err) }
	mut ancestors := path.ancestors()
	mut actual := []string{}
	for ancestor in ancestors { actual << ancestor.path.clone() }
	mut expected := []string{}
	for unix_path in ['/tmp/one/two', '/tmp/one', '/tmp', '/'] {
		expected_path := test_path_buf(&unix_path)
		expected << expected_path.as_path().to_path_buf()
	}
	assert actual == expected
}

fn test_relative_to_current_dir_resolves_relative_path() {
	cwd := std_path.current_dir() or { panic(err) }
	path := AbsolutePathBuf.relative_to_current_dir('file.txt') or { panic(err) }
	child := 'file.txt'
	child_view := std_path.Path.new(&child)
	base := cwd.as_path()
	expected := base.join_path(&child_view)
	actual := path.to_path_buf()
	assert actual.equals(&expected)
}

fn test_guard_used_in_deserialization() {
	base := absolute_test_directory()
	defer { os.rmdir_all(base) or {} }
	view := std_path.Path.new(&base)
	path := deserialize_with_base(&view, '"subdir/file.txt"')
	expected := os.join_path(base, 'subdir/file.txt')
	assert_absolute_equals(&path, &expected)
}

fn deserialize_with_base(base &std_path.Path, text string) AbsolutePathBuf {
	mut guard := AbsolutePathBufGuard.new(base)
	defer { guard.close() }
	return AbsolutePathBuf.deserialize_json(&text) or { panic(err) }
}

fn test_home_directory_root_is_expanded_in_deserialization() {
	home := dirs.home_dir() or { return }
	base := absolute_test_directory()
	defer { os.rmdir_all(base) or {} }
	view := std_path.Path.new(&base)
	path := deserialize_with_base(&view, '"~"')
	assert_absolute_equals(&path, &home)
}

fn test_home_directory_subpath_is_expanded_in_deserialization() {
	home := dirs.home_dir() or { return }
	base := absolute_test_directory()
	defer { os.rmdir_all(base) or {} }
	view := std_path.Path.new(&base)
	path := deserialize_with_base(&view, '"~/code"')
	expected := os.join_path(home, 'code')
	assert_absolute_equals(&path, &expected)
}

struct HomeAndRelativePaths {
	home     AbsolutePathBuf
	relative AbsolutePathBuf
}

fn test_explicit_home_directory_is_used_with_existing_path_guards() {
	home := absolute_test_directory()
	defer { os.rmdir_all(home) or {} }
	base := absolute_test_directory()
	defer { os.rmdir_all(base) or {} }
	home_view := std_path.Path.new(&home)
	base_view := std_path.Path.new(&base)
	paths := AbsolutePathBufGuard.with_home_directory[HomeAndRelativePaths](&home_view, fn [base_view] () HomeAndRelativePaths {
		mut guard := AbsolutePathBufGuard.new(&base_view)
		defer { guard.close() }
		home_json := '"~/code"'
		relative_json := '"project/file"'
		return HomeAndRelativePaths{
			home:     AbsolutePathBuf.deserialize_json(&home_json) or { panic(err) }
			relative: AbsolutePathBuf.deserialize_json(&relative_json) or { panic(err) }
		}
	})
	expected_home := os.join_path(home, 'code')
	expected_relative := os.join_path(base, 'project/file')
	assert_absolute_equals(&paths.home, &expected_home)
	assert_absolute_equals(&paths.relative, &expected_relative)
	text := '"project/file"'
	AbsolutePathBuf.deserialize_json(&text) or { return }
	assert false, 'base guard must clear after its scope'
}

fn test_nested_explicit_home_directories_restore_the_previous_home() {
	outer := absolute_test_directory()
	defer { os.rmdir_all(outer) or {} }
	inner := absolute_test_directory()
	defer { os.rmdir_all(inner) or {} }
	outer_view := std_path.Path.new(&outer)
	inner_view := std_path.Path.new(&inner)
	paths := AbsolutePathBufGuard.with_home_directory[HomeAndRelativePaths](&outer_view, fn [inner_view] () HomeAndRelativePaths {
		inner_path := AbsolutePathBufGuard.with_home_directory[AbsolutePathBuf](&inner_view, fn () AbsolutePathBuf {
			input := '~/project'
			return from_absolute_path(&input) or { panic(err) }
		})
		input := '~/project'
		restored := from_absolute_path(&input) or { panic(err) }
		return HomeAndRelativePaths{ home: inner_path, relative: restored }
	})
	expected_inner := os.join_path(inner, 'project')
	expected_outer := os.join_path(outer, 'project')
	assert_absolute_equals(&paths.home, &expected_inner)
	assert_absolute_equals(&paths.relative, &expected_outer)
}

fn test_home_directory_double_slash_is_expanded_in_deserialization() {
	home := dirs.home_dir() or { return }
	base := absolute_test_directory()
	defer { os.rmdir_all(base) or {} }
	view := std_path.Path.new(&base)
	path := deserialize_with_base(&view, '"~//code"')
	expected := os.join_path(home, 'code')
	assert_absolute_equals(&path, &expected)
}

fn test_canonicalize_preserving_symlinks_keeps_logical_symlink_path() {
	$if !windows {
		base := absolute_test_directory()
		defer { os.rmdir_all(base) or {} }
		real := os.join_path(base, 'real')
		link := os.join_path(base, 'link')
		os.mkdir_all(real) or { panic(err) }
		os.symlink(real, link) or { panic(err) }
		view := std_path.Path.new(&link)
		canonical := canonicalize_preserving_symlinks(&view) or { panic(err) }
		assert canonical.as_path().equals(&view)
	}
}

fn test_canonicalize_preserving_symlinks_keeps_logical_missing_child_under_symlink() {
	$if !windows {
		base := absolute_test_directory()
		defer { os.rmdir_all(base) or {} }
		real := os.join_path(base, 'real')
		link := os.join_path(base, 'link')
		os.mkdir_all(real) or { panic(err) }
		os.symlink(real, link) or { panic(err) }
		missing := os.join_path(link, 'missing.txt')
		view := std_path.Path.new(&missing)
		canonical := canonicalize_preserving_symlinks(&view) or { panic(err) }
		assert canonical.as_path().equals(&view)
	}
}

fn test_canonicalize_existing_preserving_symlinks_errors_for_missing_path() {
	base := absolute_test_directory()
	defer { os.rmdir_all(base) or {} }
	missing := os.join_path(base, 'missing')
	view := std_path.Path.new(&missing)
	canonicalize_existing_preserving_symlinks(&view) or {
		assert err is std_io.Error
		if err is std_io.Error {
			assert err.kind() == .not_found
		}
		return
	}
	assert false, 'missing path should fail canonicalization'
}

fn test_canonicalize_existing_preserving_symlinks_keeps_logical_symlink_path() {
	$if !windows {
		base := absolute_test_directory()
		defer { os.rmdir_all(base) or {} }
		real := os.join_path(base, 'real')
		link := os.join_path(base, 'link')
		os.mkdir_all(real) or { panic(err) }
		os.symlink(real, link) or { panic(err) }
		view := std_path.Path.new(&link)
		canonical := canonicalize_existing_preserving_symlinks(&view) or { panic(err) }
		assert canonical.as_path().equals(&view)
	}
}

fn test_home_directory_backslash_subpath_is_expanded_in_deserialization() {
	$if windows {
		home := dirs.home_dir() or { return }
		base := absolute_test_directory()
		defer { os.rmdir_all(base) or {} }
		view := std_path.Path.new(&base)
		input := r'~\code'
		json := serde_json.quote_string(&input)
		path := deserialize_with_base(&view, json)
		expected := os.join_path(home, 'code')
		assert_absolute_equals(&path, &expected)
	}
}

fn test_canonicalize_preserving_symlinks_avoids_verbatim_prefixes() {
	$if windows {
		base := absolute_test_directory()
		defer { os.rmdir_all(base) or {} }
		view := std_path.Path.new(&base)
		canonical := canonicalize_preserving_symlinks(&view) or { panic(err) }
		expected := dunce.canonicalize(&view) or { panic(err) }
		assert canonical.equals(&expected)
		assert !canonical.as_path().to_string_lossy().starts_with(r'\\?\')
	}
}
