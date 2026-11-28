module codex_utils_path

import io.util
import os
import std_io
import std_path

fn path_test_directory() string {
	return util.temp_dir(pattern: 'codex-path-utils-') or { panic(err) }
}

fn path_text(path &std_path.PathBuf) string {
	return path.as_path().to_path_buf()
}

fn test_symlink_cycles_fall_back_to_root_write_path() ! {
	$if unix {
		dir := path_test_directory()
		defer { os.rmdir_all(dir.clone()) or {} }
		a := os.join_path(dir.clone(), 'a')
		b := os.join_path(dir.clone(), 'b')
		os.symlink(b.clone(), a.clone())!
		os.symlink(a.clone(), b.clone())!
		view := std_path.Path.new(&a)
		resolved := resolve_symlink_write_paths(&view)!
		assert resolved.read_path == none
		assert path_text(&resolved.write_path) == a
	}
}

fn test_wsl_mnt_drive_paths_lowercase() {
	$if linux {
		normalized := normalize_for_wsl_with_flag(std_path.PathBuf.from('/mnt/C/Users/Dev'),
			/*is_wsl*/
			true)
		assert path_text(&normalized) == '/mnt/c/users/dev'
	}
}

fn test_wsl_non_drive_paths_unchanged() {
	$if linux {
		path := std_path.PathBuf.from('/mnt/cc/Users/Dev')
		normalized := normalize_for_wsl_with_flag(path.clone(), /*is_wsl*/
			true)
		assert normalized == path
	}
}

fn test_wsl_non_mnt_paths_unchanged() {
	$if linux {
		path := std_path.PathBuf.from('/home/Dev')
		normalized := normalize_for_wsl_with_flag(path.clone(), /*is_wsl*/
			true)
		assert normalized == path
	}
}

fn test_windows_verbatim_paths_are_simplified() {
	$if windows {
		path := std_path.PathBuf.from(r'\\?\D:\c\x\worktrees\2508\swift-base')
		normalized := normalize_for_native_workdir_with_flag(path, /*is_windows*/
			true)
		assert path_text(&normalized) == r'D:\c\x\worktrees\2508\swift-base'
	}
}

fn test_non_windows_paths_are_unchanged() {
	path := std_path.PathBuf.from(r'\\?\D:\c\x\worktrees\2508\swift-base')
	normalized := normalize_for_native_workdir_with_flag(path.clone(), /*is_windows*/
		false)
	assert normalized == path
}

fn test_matches_identical_existing_paths() {
	dir := path_test_directory()
	defer { os.rmdir_all(dir.clone()) or {} }
	view := std_path.Path.new(&dir)
	assert paths_match_after_normalization(&view, &view)
}

fn test_falls_back_to_raw_equality_when_paths_cannot_be_normalized() {
	missing := 'missing'
	first := std_path.Path.new(&missing)
	second := std_path.Path.new(&missing)
	assert paths_match_after_normalization(&first, &second)
	missing_a := 'missing-a'
	missing_b := 'missing-b'
	left := std_path.Path.new(&missing_a)
	right := std_path.Path.new(&missing_b)
	assert !paths_match_after_normalization(&left, &right)
}

fn test_matches_windows_verbatim_paths() {
	$if windows {
		dir := path_test_directory()
		defer { os.rmdir_all(dir.clone()) or {} }
		verbatim_dir := '\\\\?\\${dir}'
		left := std_path.Path.new(&verbatim_dir)
		right := std_path.Path.new(&dir)
		assert paths_match_after_normalization(&left, &right)
	}
}

fn test_wsl_uses_components_and_preserves_non_ascii_bytes() {
	$if linux {
		input := std_path.PathBuf.from('/./MNT//C/Users/Éva')
		normalized := normalize_for_wsl_with_flag(input, true)
		assert path_text(&normalized) == '/./mnt//c/users/Éva'
		disabled := std_path.PathBuf.from('/mnt/C/Users/Dev')
		result := normalize_for_wsl_with_flag(disabled.clone(), false)
		assert result == disabled
		for invalid in ['/mnt/é/Users/Dev', 'mnt/C/Users/Dev', '/mnt/../C/Users/Dev'] {
			path := std_path.PathBuf.from(invalid.clone())
			assert normalize_for_wsl_with_flag(path.clone(), true) == path
		}
	}
}

fn test_symlink_resolution_follows_relative_and_missing_targets() ! {
	$if unix {
		dir := path_test_directory()
		defer { os.rmdir_all(dir.clone()) or {} }
		nested := os.join_path(dir.clone(), 'nested')
		os.mkdir(nested.clone())!
		first := os.join_path(dir.clone(), 'first')
		second := os.join_path(nested.clone(), 'second')
		target := os.join_path(dir.clone(), 'target')
		os.symlink('nested/second', first.clone())!
		os.symlink('../target', second.clone())!
		view := std_path.Path.new(&first)
		resolved := resolve_symlink_write_paths(&view)!
		read := resolved.read_path or { return error('expected missing final target') }
		assert path_text(&read) == target
		assert path_text(&resolved.write_path) == target
		contents := 'written through a resolved link'
		write_view := resolved.write_path.as_path()
		write_atomically(&write_view, &contents)!
		assert os.is_link(first.clone())
		assert os.is_link(second.clone())
		assert os.read_file(target.clone())! == contents
		assert os.read_file(first.clone())! == contents
	}
}

fn test_symlink_resolution_has_no_fixed_chain_length_limit() ! {
	$if unix {
		dir := path_test_directory()
		defer { os.rmdir_all(dir.clone()) or {} }
		for index in 0 .. 80 {
			link := os.join_path(dir.clone(), 'link-${index}')
			os.symlink('link-${index + 1}', link)!
		}
		first := os.join_path(dir.clone(), 'link-0')
		target := os.join_path(dir.clone(), 'link-80')
		view := std_path.Path.new(&first)
		resolved := resolve_symlink_write_paths(&view)!
		read := resolved.read_path or { return error('expected final target') }
		assert path_text(&read) == target
		assert path_text(&resolved.write_path) == target
	}
}

fn test_atomic_write_creates_parents_replaces_existing_file_and_cleans_temporary_name() ! {
	dir := path_test_directory()
	defer { os.rmdir_all(dir.clone()) or {} }
	parent := os.join_path(dir.clone(), 'nested', 'config')
	target := os.join_path(parent.clone(), 'config.json')
	view := std_path.Path.new(&target)
	first := 'old'
	second := 'new\x00bytes 東京'
	write_atomically(&view, &first)!
	assert os.read_file(target.clone())! == first
	write_atomically(&view, &second)!
	assert os.read_file(target.clone())! == second
	assert os.ls(parent.clone())! == ['config.json']
	$if unix {
		assert (os.stat(target.clone())!).mode & 0o777 == 0o600
	}
}

fn test_atomic_write_preserves_destination_and_cleans_up_on_persist_error() ! {
	dir := path_test_directory()
	defer { os.rmdir_all(dir.clone()) or {} }
	target := os.join_path(dir.clone(), 'existing-directory')
	os.mkdir(target.clone())!
	view := std_path.Path.new(&target)
	contents := 'cannot replace a directory'
	if _ := write_atomically(&view, &contents) {
		assert false, 'expected persistence error'
	}
	assert os.is_dir(target.clone())
	assert os.ls(dir.clone())! == ['existing-directory']
}

fn test_atomic_write_rejects_paths_without_parent() {
	empty := ''
	view := std_path.Path.new(&empty)
	contents := 'unused'
	if _ := write_atomically(&view, &contents) {
		assert false
	} else {
		assert err is std_io.Error
		if err is std_io.Error {
			assert err.kind() == .invalid_input
		}
	}
}

fn test_path_operations_borrow_heap_owners_repeatedly() ! {
	$if ownership ? {
		dir := path_test_directory()
		defer { os.rmdir_all(dir.clone()) or {} }
		path := os.join_path(dir.clone(), 'settings').to_owned()
		contents := 'heap-owned configuration'.to_owned()
		view := std_path.Path.new(&path)
		for _ in 0 .. 3 {
			write_atomically(&view, &contents)!
			resolved := resolve_symlink_write_paths(&view)!
			assert path_text(&resolved.write_path) == path
			assert paths_match_after_normalization(&view, &view)
		}
		assert contents == 'heap-owned configuration'
		assert os.read_file(path.clone())! == contents
		assert path.ends_with('settings')
	}
}
