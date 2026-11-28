module std_fs

// STUB: Test access to Rust's native Windows user-path and maybe-verbatim adapters.
fn C.codex_path_user_windows(&u16, &i32) &u16
// STUB: Test access to the owning UTF-16 path conversion.
fn C.codex_path_get_long_windows(&u16, int, &i32) &u16

fn windows_user_path_for_test(input string) !string {
	$if windows {
		mut code := i32(0)
		native := C.codex_path_user_windows(input.to_wide(), &code)
		if native == unsafe { nil } { return native_io_error(code) }
		defer { unsafe { free(native) } }
		return unsafe { string_from_wide(native) }
	} $else {
		return input
	}
}

fn windows_maybe_verbatim_for_test(input string) !string {
	$if windows {
		mut code := i32(0)
		native := C.codex_path_get_long_windows(input.to_wide(), 1, &code)
		if native == unsafe { nil } { return native_io_error(code) }
		defer { unsafe { free(native) } }
		return unsafe { string_from_wide(native) }
	} $else {
		return input
	}
}

fn test_windows_user_path_strips_only_safe_disk_and_unc_prefixes() ! {
	$if windows {
		assert windows_user_path_for_test(r'\\?\C:\ordinary\file')! == r'C:\ordinary\file'
		assert windows_user_path_for_test(r'\\?\UNC\server\share\file')! == r'\\server\share\file'
		for input in [r'\\?\C:\parent\..\file', r'\\?\C:\file.', r'\\?\C:\file ',
			r'\\?\UNC\server\share\parent\..\file', r'\\?\Volume{example}\file'] {
			assert windows_user_path_for_test(input.clone())! == input
		}
		long_path := r'\\?\C:\' + 'x'.repeat(260)
		assert windows_user_path_for_test(long_path.clone())! == long_path
	}
}

fn test_windows_maybe_verbatim_preserves_short_absolute_and_extends_long_paths() ! {
	$if windows {
		for input in [r'C:\ordinary\file', r'\\server\share\file', r'\\?\C:\verbatim\..\file',
			r'\??\C:\nt\..\file'] {
			assert windows_maybe_verbatim_for_test(input.clone())! == input
		}
		long_disk := r'C:\' + 'x'.repeat(250)
		assert windows_maybe_verbatim_for_test(long_disk.clone())! == r'\\?\' + long_disk
		long_unc := r'\\server\share\' + 'x'.repeat(250)
		assert windows_maybe_verbatim_for_test(long_unc.clone())! == r'\\?\UNC\server\share\' + 'x'.repeat(250)
	}
}
