module std_fs

import io.util
import os
import std_io
import std_path

fn test_create_dir_all_preserves_existing_directory_and_file_errors() ! {
	dir := util.temp_dir(pattern: 'codex-fs-path-')!
	defer { os.rmdir_all(dir.clone()) or {} }
	nested := os.join_path(dir.clone(), 'first', 'second')
	view := std_path.Path.new(&nested)
	create_dir_all(&view)!
	create_dir_all(&view)!
	assert view.is_dir()
	file := os.join_path(dir.clone(), 'file')
	os.write_file(file.clone(), 'retained')!
	file_view := std_path.Path.new(&file)
	if _ := create_dir_all(&file_view) {
		assert false, 'an existing regular file must remain an error'
	} else {
		assert err is std_io.Error
		if err is std_io.Error {
			assert err.kind() == .already_exists
		}
	}
	assert os.read_file(file.clone())! == 'retained'
	empty := ''
	empty_view := std_path.Path.new(&empty)
	create_dir_all(&empty_view)!
}

fn test_read_link_preserves_native_missing_errors_and_literal_targets() ! {
	dir := util.temp_dir(pattern: 'codex-fs-link-')!
	defer { os.rmdir_all(dir.clone()) or {} }
	missing := os.join_path(dir.clone(), 'missing')
	missing_view := std_path.Path.new(&missing)
	if _ := read_link(&missing_view) {
		assert false, 'a missing link must return NotFound'
	} else {
		assert err is std_io.Error
		if err is std_io.Error {
			assert err.kind() == .not_found
			assert err.code() != 0
		}
	}
	$if unix {
		target := r'folder\literal/../target'
		link := os.join_path(dir.clone(), 'link')
		os.symlink(target.clone(), link.clone())!
		view := std_path.Path.new(&link)
		actual := read_link(&view)!
		assert actual.as_path().to_path_buf() == target
	}
}

fn test_create_dir_all_preserves_permission_denied() ! {
	$if unix {
		if os.geteuid() == 0 { return }
		dir := util.temp_dir(pattern: 'codex-fs-permission-')!
		defer {
			os.chmod(dir.clone(), 0o700) or {}
			os.rmdir_all(dir.clone()) or {}
		}
		os.chmod(dir.clone(), 0o500)!
		nested := os.join_path(dir.clone(), 'first', 'second')
		view := std_path.Path.new(&nested)
		if _ := create_dir_all(&view) {
			assert false, 'a non-writable parent must return PermissionDenied'
		} else {
			assert err is std_io.Error
			if err is std_io.Error {
				assert err.kind() == .permission_denied
			}
		}
		assert os.ls(dir.clone())!.len == 0
	}
}

fn test_native_error_classification_keeps_source_kinds_and_codes() {
	$if windows {
		assert native_io_error(5).kind() == .permission_denied
		assert native_io_error(183).kind() == .already_exists
		assert native_io_error(995).kind() == .timed_out
		assert native_io_error(32).kind() == .other
		assert native_io_error(123).kind() == .other
		assert native_io_error(123).code() == 123
	} $else {
		assert native_io_error(C.ENOENT).kind() == .not_found
		assert native_io_error(C.EINTR).kind() == .interrupted
		assert native_io_error(C.EACCES).kind() == .permission_denied
		assert native_io_error(C.EEXIST).kind() == .already_exists
		assert native_io_error(C.ENOTDIR).kind() == .other
		assert native_io_error(C.ENOTDIR).code() == C.ENOTDIR
	}
}
