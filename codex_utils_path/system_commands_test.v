module codex_utils_path

import dunce
import io.util
import os
import std_path

fn test_resolves_only_executables_inside_installation_directories() ! {
	root := util.temp_dir(pattern: 'codex-system-command-')!
	defer { os.rmdir_all(root.clone()) or {} }
	bin := os.join_path(root.clone(), 'bin')
	os.mkdir(bin.clone())!
	suffix := $if windows { '.exe' } $else { '' }
	executable := os.join_path(bin.clone(), 'helper${suffix}')
	os.write_file(executable.clone(), 'installed helper')!
	$if unix {
		os.chmod(executable.clone(), /*mode*/
			0o755)!
	}
	bin_view := std_path.Path.new(&bin)
	directories := [dunce.canonicalize(&bin_view)!]
	executable_view := std_path.Path.new(&executable)
	expected := dunce.canonicalize(&executable_view)!
	name := 'helper'
	resolved := executable_in_directories(&name, &directories) or { return error('missing helper') }
	assert resolved == expected
	escape := '../helper'
	missing := 'missing'
	assert executable_in_directories(&escape, &directories) == none
	assert executable_in_directories(&missing, &directories) == none
	$if unix {
		outside := os.join_path(root.clone(), 'outside')
		os.rename(executable.clone(), outside.clone())!
		os.symlink(outside.clone(), executable.clone())!
		assert executable_in_directories(&name, &directories) == none
	}
}
