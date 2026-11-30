module std_process

import os
import time
import std_env
import std_io
import std_path

// Original native tests from Rust 1.95 std/sys/process/windows/tests.rs,
// pinned at 59807616e1fa2540724bfbac14d7976d7e4a3860. The platform filename
// preserves their Windows-only selection; they are not empty tests on Unix.
struct WindowsEnvironmentCase {
	first  string
	second string
}

// On Windows, environment args preserve case but comparisons ignore case.
// See Rust #85242.
fn test_windows_source_env_unicode_case() {
	cases := [
		WindowsEnvironmentCase{ first: 'ä', second: 'Ä' },
		WindowsEnvironmentCase{ first: 'ß', second: 'SS' },
		WindowsEnvironmentCase{ first: 'Ä', second: 'Ö' },
		WindowsEnvironmentCase{ first: 'Ä', second: 'Ö' },
		WindowsEnvironmentCase{ first: 'I', second: 'İ' },
		WindowsEnvironmentCase{ first: 'I', second: 'i' },
		WindowsEnvironmentCase{ first: 'I', second: 'ı' },
		WindowsEnvironmentCase{ first: 'i', second: 'I' },
		WindowsEnvironmentCase{ first: 'i', second: 'İ' },
		WindowsEnvironmentCase{ first: 'i', second: 'ı' },
		WindowsEnvironmentCase{ first: 'İ', second: 'I' },
		WindowsEnvironmentCase{ first: 'İ', second: 'i' },
		WindowsEnvironmentCase{ first: 'İ', second: 'ı' },
		WindowsEnvironmentCase{ first: 'ı', second: 'I' },
		WindowsEnvironmentCase{ first: 'ı', second: 'i' },
		WindowsEnvironmentCase{ first: 'ı', second: 'İ' },
		WindowsEnvironmentCase{ first: 'ä', second: 'Ä' },
		WindowsEnvironmentCase{ first: 'ß', second: 'SS' },
		WindowsEnvironmentCase{ first: 'Ä', second: 'Ö' },
		WindowsEnvironmentCase{ first: 'Ä', second: 'Ö' },
		WindowsEnvironmentCase{ first: 'I', second: 'İ' },
		WindowsEnvironmentCase{ first: 'I', second: 'i' },
		WindowsEnvironmentCase{ first: 'I', second: 'ı' },
		WindowsEnvironmentCase{ first: 'i', second: 'I' },
		WindowsEnvironmentCase{ first: 'i', second: 'İ' },
		WindowsEnvironmentCase{ first: 'i', second: 'ı' },
		WindowsEnvironmentCase{ first: 'İ', second: 'I' },
		WindowsEnvironmentCase{ first: 'İ', second: 'i' },
		WindowsEnvironmentCase{ first: 'İ', second: 'ı' },
		WindowsEnvironmentCase{ first: 'ı', second: 'I' },
		WindowsEnvironmentCase{ first: 'ı', second: 'i' },
		WindowsEnvironmentCase{ first: 'ı', second: 'İ' },
	]
	one := '1'
	two := '2'
	for index in 0 .. cases.len {
		entry := &cases[index]
		mut command := Command.new_owned(std_path.PathBuf.from('cmd'))
		command.env(&entry.first, &one)
		command.env(&entry.second, &two)
		windows_set_env_for_test(&entry.first, &one) or { panic(err) }
		windows_set_env_for_test(&entry.second, &two) or { panic(err) }
		// Compare Command overrides with real SetEnvironmentVariableW results
		// for strings which may or may not be case-folded by this Windows version.
		mut changes := command.get_envs()
		for {
			change := changes.next() or { break }
			actual := std_env.var_os_native(change.name) or { panic('missing native environment value') }
			assert change.value.present
			assert actual.bytes == change.value.value.bytes, 'command environment mismatch: ${entry.first} ${entry.second}'
		}
	}
}

// UWP applications run in a restricted environment; this targets desktop Windows.
fn test_windows_source_exe_resolver() {
	no_child_path := ''
	current_exe := std_env.current_exe() or { panic(err) }
	view := current_exe.as_path()
	current := view.to_path_buf()
	// Test a full path, with and without the exe extension.
	windows_resolve_for_test(&current, true, &no_child_path, false) or { panic(err) }
	extension := os.file_ext(current)
	without_extension := current[..current.len - extension.len]
	windows_resolve_for_test(&without_extension, true, &no_child_path, false) or { panic(err) }
	// Test lone file names.
	for program in ['cmd', 'cmd.exe', 'cmd.EXE', 'fc'] {
		windows_resolve_for_test(&program, true, &no_child_path, false) or { panic(err) }
	}
	// Invalid names, including a trailing slash with no filename, are InvalidInput.
	for program in ['', '\x00', 'C:\\Path\\to\\'] {
		windows_resolve_for_test(&program, true, &no_child_path, false) or {
			assert err is std_io.Error
			if err is std_io.Error {
				assert err.kind() == .invalid_input
			}
			continue
		}
		assert false, 'invalid program path resolved successfully'
	}
	// Some following tests may need changes if resolve_exe behavior changes.
	// The resolver searches system directories even when parent PATH is absent.
	cmd := 'cmd.exe'
	windows_resolve_for_test(&cmd, false, &no_child_path, false) or { panic(err) }
	// The application's directory is also searched.
	filename := os.file_name(current)
	windows_resolve_for_test(&filename, false, &no_child_path, false) or { panic(err) }
	// Create a temporary directory and a broken symlink.
	directory := os.join_path(os.vtmp_dir(), 'codex-windows-resolver-${os.getpid()}')
	os.mkdir_all(directory) or { panic(err) }
	defer { os.rmdir_all(directory) or {} }
	link := os.join_path(directory, 'exists.exe')
	missing := '<DOES NOT EXIST>'
	ci := 'CI'
	is_ci := std_env.var_os(&ci) != none
	// Skip the broken-link check outside CI when symlink creation is unavailable.
	windows_symlink_for_test(&missing, &link) or {
		assert !is_ci, err.msg()
		return
	}
	program := 'exists.exe'
	windows_resolve_for_test(&program, false, &directory, true) or { panic(err) }
}

// Test the synchronous fallback for overlapped I/O. This belongs here, as in
// Rust, to provide access to the selected ChildPipe implementation.
fn test_windows_source_overlapped_handle_fallback() {
	mut ours := voidptr(unsafe { nil })
	mut theirs := voidptr(unsafe { nil })
	windows_native_fixture_result(C.cpw_child_pipe(1, 0, &ours, &theirs)) or { panic(err) }
	defer {
		C.cpw_close(theirs)
		C.cpw_close(ours)
	}
	// The source's thread::scope body sleeps and writes without spawning a worker.
	time.sleep(100 * time.millisecond)
	message := 'hello world!'
	mut written := usize(0)
	windows_native_fixture_result(C.cpw_fixture_sync_write(theirs, message.str, usize(message.len), &written)) or { panic(err) }
	// The pipe is asynchronous. The synchronous read must complete through the
	// Handle fallback before its stack buffer can go out of scope.
	mut buffer := [1024]u8{}
	mut read := usize(0)
	windows_native_fixture_result(C.cpw_sync_read(ours, &buffer[0], usize(buffer.len), &read)) or { panic(err) }
}
