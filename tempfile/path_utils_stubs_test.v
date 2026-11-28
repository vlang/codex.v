module tempfile

import io.util
import os
import std_io
import std_path

fn test_new_in_reports_missing_parent_and_cleans_failed_persistence() ! {
	dir := util.temp_dir(pattern: 'codex-temp-file-')!
	defer { os.rmdir_all(dir.clone()) or {} }
	missing := os.join_path(dir.clone(), 'missing')
	missing_view := std_path.Path.new(&missing)
	if mut file := NamedTempFile.new_in(&missing_view) {
		file.close()
		assert false, 'new_in must not create its missing parent'
	} else {
		assert err is std_io.Error
		if err is std_io.Error {
			assert err.kind() == .not_found
		}
	}
	assert os.ls(dir.clone())!.len == 0
	view := std_path.Path.new(&dir)
	mut file := NamedTempFile.new_in(&view)!
	defer { file.close() }
	contents := 'retained until cleanup'
	file.write_all(&contents)!
	destination := os.join_path(dir.clone(), 'directory')
	os.mkdir(destination.clone())!
	destination_view := std_path.Path.new(&destination)
	if _ := file.persist(&destination_view) {
		assert false, 'a temporary file cannot replace a directory'
	}
	assert os.ls(dir.clone())!.len == 2
	file.close()
	file.close()
	assert os.ls(dir.clone())! == ['directory']
}

fn test_exclusive_temp_creation_preserves_already_exists_and_original_bytes() ! {
	dir := util.temp_dir(pattern: 'codex-temp-exclusive-')!
	defer { os.rmdir_all(dir.clone()) or {} }
	path := os.join_path(dir.clone(), 'reserved')
	mut code := i32(0)
	first := C.codex_named_temp_create(path.str, &code)
	assert first != unsafe { nil }, 'native creation failed with code ${code}'
	defer { C.codex_named_temp_close(first) }
	contents := 'original bytes'
	assert C.codex_named_temp_write(first, contents.str, usize(contents.len)) == 0
	second := C.codex_named_temp_create(path.str, &code)
	if second != unsafe { nil } {
		C.codex_named_temp_close(second)
		assert false, 'CREATE_NEW/O_EXCL must preserve the original file'
	}
	assert temp_file_error(code).kind() == .already_exists
	assert os.read_file(path.clone())! == contents
}

fn test_new_in_preserves_permission_denied() ! {
	$if unix {
		if os.geteuid() == 0 { return }
		dir := util.temp_dir(pattern: 'codex-temp-permission-')!
		defer {
			os.chmod(dir.clone(), 0o700) or {}
			os.rmdir_all(dir.clone()) or {}
		}
		os.chmod(dir.clone(), 0o500)!
		view := std_path.Path.new(&dir)
		if mut file := NamedTempFile.new_in(&view) {
			file.close()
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

fn test_relative_temp_parent_becomes_absolute_without_normalizing_components() ! {
	relative := 'nested/../leaf'
	view := std_path.Path.new(&relative)
	absolute := absolute_temp_parent(&view)!
	cwd := std_path.current_dir()!
	separator := $if windows { '\\' } $else { '/' }
	assert absolute.as_path().to_path_buf() == cwd.as_path().to_path_buf() + separator + relative
}

fn test_temp_file_borrows_heap_paths_and_contents_repeatedly() ! {
	$if ownership ? {
		dir := util.temp_dir(pattern: 'codex-temp-ownership-')!
		defer { os.rmdir_all(dir.clone()) or {} }
		parent := dir.to_owned()
		contents := 'owned UTF-8 東京'.to_owned()
		view := std_path.Path.new(&parent)
		for _ in 0 .. 3 {
			mut file := NamedTempFile.new_in(&view)!
			file.write_all(&contents)!
			file.write_all(&contents)!
			file.close()
		}
		assert parent == dir
		assert contents == 'owned UTF-8 東京'
		assert os.ls(dir.clone())!.len == 0
	}
}
