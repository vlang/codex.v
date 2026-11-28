module std_path

import io.util
import os
import std_io

// STUB: Test the preflight adapter's retained legacy error tags at its C boundary.
fn C.codex_preflight_error_kind(i32) i32

fn test_native_path_errors_preserve_represented_kinds_and_original_codes() {
	$if windows {
		for code in [i32(2), 3, 15, 53, 67] {
			failure := absolute_path_native_error(code)
			assert failure.kind() == .not_found
			assert failure.code() == code
			assert C.codex_preflight_error_kind(code) == 1
		}
		assert absolute_path_native_error(5).kind() == .permission_denied
		assert C.codex_preflight_error_kind(5) == 3
		assert absolute_path_native_error(87).kind() == .invalid_input
		assert C.codex_preflight_error_kind(87) == 2
		assert absolute_path_native_error(123).kind() == .other
		assert absolute_path_native_error(123).code() == 123
		assert C.codex_preflight_error_kind(123) == 0
		assert absolute_path_native_error(995).kind() == .timed_out
	} $else {
		assert absolute_path_native_error(C.ENOENT).kind() == .not_found
		assert C.codex_preflight_error_kind(C.ENOENT) == 1
		assert absolute_path_native_error(C.EINVAL).kind() == .invalid_input
		assert C.codex_preflight_error_kind(C.EINVAL) == 2
		assert absolute_path_native_error(C.EACCES).kind() == .permission_denied
		assert C.codex_preflight_error_kind(C.EACCES) == 3
		assert absolute_path_native_error(C.EINTR).kind() == .interrupted
		assert absolute_path_native_error(C.ENOTDIR).kind() == .other
		assert absolute_path_native_error(C.ENOTDIR).code() == C.ENOTDIR
		assert C.codex_preflight_error_kind(C.ENOTDIR) == 0
	}
}

fn test_try_exists_and_metadata_preserve_missing_and_invalid_paths() ! {
	dir := util.temp_dir(pattern: 'codex-path-classification-')!
	defer { os.rmdir_all(dir.clone()) or {} }
	missing := os.join_path(dir.clone(), 'missing')
	view := Path.new(&missing)
	assert !view.try_exists()!
	if _ := view.symlink_metadata_is_symlink() {
		assert false, 'missing metadata must preserve NotFound'
	} else {
		assert err is std_io.Error
		if err is std_io.Error {
			assert err.kind() == .not_found
		}
	}
	invalid := dir + '\x00ignored'
	invalid_view := Path.new(&invalid)
	if _ := invalid_view.try_exists() {
		assert false, 'a native NUL must not truncate the path'
	} else {
		assert err is std_io.Error
		if err is std_io.Error {
			assert err.kind() == .invalid_input
		}
	}
}

fn test_try_exists_preserves_permission_denied_instead_of_reporting_missing() ! {
	$if unix {
		if os.geteuid() == 0 { return }
		dir := util.temp_dir(pattern: 'codex-path-access-')!
		defer {
			os.chmod(dir.clone(), 0o700) or {}
			os.rmdir_all(dir.clone()) or {}
		}
		os.chmod(dir.clone(), 0)!
		blocked := os.join_path(dir.clone(), 'child')
		view := Path.new(&blocked)
		if _ := view.try_exists() {
			assert false, 'an inaccessible parent must preserve PermissionDenied'
		} else {
			assert err is std_io.Error
			if err is std_io.Error {
				assert err.kind() == .permission_denied
			}
		}
	}
}
