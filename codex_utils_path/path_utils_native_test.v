module codex_utils_path

import io.util
import os
import std_path

fn test_atomic_write_preserves_literal_unix_backslashes_in_parent_and_filename() ! {
	$if unix {
		dir := util.temp_dir(pattern: 'codex-path-native-')!
		parent := dir + r'/literal\parent'
		target := parent + r'/config\name.json'
		// V's rmdir_all joins names with Windows separators even on Unix, so
		// remove these exact native names before cleaning the ordinary parent.
		defer {
			os.rm(target.clone()) or {}
			os.rmdir(parent.clone()) or {}
			os.rmdir_all(dir.clone()) or {}
		}
		view := std_path.Path.new(&target)
		contents := 'literal native path bytes'
		write_atomically(&view, &contents)!
		write_atomically(&view, &contents)!
		assert os.read_file(target.clone())! == contents
		assert os.ls(dir.clone())! == [r'literal\parent']
		assert os.ls(parent.clone())! == [r'config\name.json']
	}
}
