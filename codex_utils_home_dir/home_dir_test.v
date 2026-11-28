module codex_utils_home_dir

import codex_utils_absolute_path
import dirs
import os
import std_fmt
import std_io
import std_path

fn temp_home(name string) string {
	path := os.join_path(os.temp_dir(), 'codex-home-dir-${os.getpid()}-${name}')
	os.mkdir_all(path.clone()) or { panic(err) }
	return path
}

fn test_find_codex_home_env_missing_path_is_fatal() {
	root := temp_home('missing')
	defer { os.rmdir_all(root.clone()) or {} }
	missing := os.join_path(root.clone(), 'missing-codex-home')
	if _ := find_codex_home_from_env(CodexHomeEnvironment.some(&missing)) {
		assert false, 'missing CODEX_HOME'
	} else {
		assert err is std_io.Error
		if err is std_io.Error {
			assert err.kind() == .not_found
		}
		assert err.msg().contains('CODEX_HOME'), 'unexpected error: ${err}'
	}
}

fn test_find_codex_home_env_file_path_is_fatal() {
	root := temp_home('file')
	defer { os.rmdir_all(root.clone()) or {} }
	file_path := os.join_path(root.clone(), 'codex-home.txt')
	os.write_file(file_path.clone(), 'not a directory') or { panic(err) }
	if _ := find_codex_home_from_env(CodexHomeEnvironment.some(&file_path)) {
		assert false, 'file CODEX_HOME'
	} else {
		assert err is std_io.Error
		if err is std_io.Error {
			assert err.kind() == .invalid_input
		}
		assert err.msg().contains('not a directory'), 'unexpected error: ${err}'
	}
}

fn test_find_codex_home_env_valid_directory_canonicalizes() {
	root := temp_home('valid')
	defer { os.rmdir_all(root.clone()) or {} }
	resolved := find_codex_home_from_env(CodexHomeEnvironment.some(&root)) or { panic(err) }
	expected_path := std_path.PathBuf.from(root.clone()).canonicalize() or { panic(err) }
	expected_view := expected_path.as_path()
	expected_text := expected_view.to_path_buf()
	expected := codex_utils_absolute_path.from_absolute_path(&expected_text) or { panic(err) }
	assert resolved == expected
}

fn test_find_codex_home_without_env_uses_default_home_dir() {
	// codex_home_env: None, preserving the source test's explicit missing override.
	resolved := find_codex_home_from_env(CodexHomeEnvironment{}) or { panic(err) }
	home := dirs.home_dir() or { panic('home dir') }
	expected_text := os.join_path(home, '.codex')
	expected := codex_utils_absolute_path.from_absolute_path(&expected_text) or { panic(err) }
	assert resolved == expected
}

fn test_home_directory_borrows_heap_owned_overrides_repeatedly() {
	root := temp_home('borrowed')
	defer { os.rmdir_all(root.clone()) or {} }
	mut input := root.clone()
	$if ownership ? {
		input = input.to_owned()
	}
	first := find_codex_home_from_env(CodexHomeEnvironment.some(&input)) or { panic(err) }
	second := find_codex_home_from_env(CodexHomeEnvironment.some(&input)) or { panic(err) }
	assert first == second
	assert input == root
}

fn test_missing_home_diagnostic_preserves_rust_debug_escaping() {
	root := temp_home('escaped')
	defer { os.rmdir_all(root.clone()) or {} }
	name := $if windows { "missing-'-home" } $else { 'missing-"-\n-home' }
	missing := os.join_path(root.clone(), name)
	if _ := find_codex_home_from_env(CodexHomeEnvironment.some(&missing)) {
		assert false
	} else {
		assert err.msg() == 'CODEX_HOME points to ${std_fmt.debug_string(&missing)}, but that path does not exist'
	}
}

fn test_configured_home_follows_directory_symlinks() {
	$if unix {
		root := temp_home('symlink')
		defer { os.rmdir_all(root.clone()) or {} }
		target := os.join_path(root.clone(), 'target')
		link := os.join_path(root.clone(), 'link')
		os.mkdir(target.clone()) or { panic(err) }
		os.symlink(target.clone(), link.clone()) or { panic(err) }
		resolved := find_codex_home_from_env(CodexHomeEnvironment.some(&link)) or { panic(err) }
		assert resolved.path == os.real_path(target.clone())
	}
}

fn test_canonicalize_reports_missing_paths_instead_of_returning_the_input() {
	root := temp_home('canonical-missing')
	defer { os.rmdir_all(root.clone()) or {} }
	missing := std_path.PathBuf.from(os.join_path(root.clone(), 'missing'))
	if _ := missing.canonicalize() {
		assert false
	} else {
		assert err is std_io.Error
		if err is std_io.Error {
			assert err.kind() == .not_found
		}
	}
}
