// Installed helper discovery for automatic work before workspace trust.
//
// Only OS and conventional package-manager locations are trusted, never ambient
// PATH or the working directory. Custom installations fall back to no helper.
// This assumes the installed software directories themselves are trusted; it
// does not defend against an attacker who can modify system installations.
module codex_utils_path

import dunce
import os
import std_path

// Finds an installed helper without consulting PATH, PATHEXT, or the working directory.
pub fn system_executable(name &string) ?std_path.PathBuf {
	directories := system_directories()
	return executable_in_directories(name, &directories)
}

// Child-process PATH for automatic helpers, not for user-requested tools.
pub fn system_path() !string {
	directories := system_directories()
	if directories.len == 0 {
		return error('no trusted executable directories')
	}
	mut joined := []string{cap: directories.len}
	for index in 0 .. directories.len {
		view := directories[index].as_path()
		directory := view.to_path_buf()
		$if windows {
			if directory.contains('"') {
				return error('path segment contains quote')
			}
			joined << if directory.contains(';') { '"${directory}"' } else { directory }
		} $else {
			if directory.contains(':') {
				return error('path segment contains separator')
			}
			joined << directory
		}
	}
	return joined.join($if windows { ';' } $else { ':' })
}

fn executable_in_directories(name &string, directories &[]std_path.PathBuf) ?std_path.PathBuf {
	// Do not allow callers to accidentally escape the installation directories.
	name_path := std_path.Path.new(name)
	if (name_path.file_name() or { return none }) != *name || name.contains('\x00') {
		return none
	}
	suffix := $if windows { '.exe' } $else { '' }
	executable_name := '${*name}${suffix}'
	roots := installation_roots()
	for index in 0 .. directories.len {
		directory := &(*directories)[index]
		directory_view := directory.as_path()
		candidate := directory_view.join(&executable_name)
		candidate_view := std_path.Path.new(&candidate)
		executable := dunce.canonicalize(&candidate_view) or { continue }
		executable_view := executable.as_path()
		// A symlink into a workspace is not an installed executable. Package
		// manager links may target sibling libexec/Cellar directories.
		mut installed := false
		for root_index in 0 .. directories.len {
			root := (*directories)[root_index].as_path()
			if executable_view.starts_with(&root) {
				installed = true
				break
			}
		}
		if !installed {
			for root_index in 0 .. roots.len {
				root := roots[root_index].as_path()
				if executable_view.starts_with(&root) {
					installed = true
					break
				}
			}
		}
		if !installed || !executable_view.is_file() {
			continue
		}
		$if !windows {
			mode := os.stat(executable_view.to_path_buf()) or { continue }
			if mode.mode & 0o111 == 0 {
				continue
			}
		}
		return executable
	}
	return none
}

fn installation_roots() []std_path.PathBuf {
	$if windows {
		return windows_installation_roots()
	} $else {
		mut roots := []std_path.PathBuf{}
		for path in ['/usr/bin', '/bin', '/usr/sbin', '/sbin', '/usr/local', '/opt/homebrew',
			'/opt/local', '/Library/Developer/CommandLineTools',
			'/Applications/Xcode.app/Contents/Developer', '/nix/store', '/mnt/c/Windows/System32'] {
			roots << std_path.PathBuf.from(path.clone())
		}
		return roots
	}
}

fn system_directories() []std_path.PathBuf {
	roots := installation_roots()
	mut candidates := []string{}
	$if windows {
		for index in 0 .. roots.len {
			root := roots[index].as_path()
			for child in ['Git/cmd', 'Git/mingw64/bin', 'Git/usr/bin'] {
				candidates << root.join(&child)
			}
			candidates << root.to_path_buf()
		}
	} $else {
		candidates = ['/opt/homebrew/bin', '/usr/local/bin', '/opt/local/bin',
			'/Library/Developer/CommandLineTools/usr/bin',
			'/Applications/Xcode.app/Contents/Developer/usr/bin', '/usr/bin', '/bin', '/usr/sbin',
			'/sbin']
		$if linux {
			if is_wsl() {
				candidates << '/mnt/c/Windows/System32'
			}
		}
	}
	mut directories := []std_path.PathBuf{}
	for candidate in candidates {
		view := std_path.Path.new(&candidate)
		canonical := dunce.canonicalize(&view) or { continue }
		canonical_view := canonical.as_path()
		for index in 0 .. roots.len {
			root := roots[index].as_path()
			if canonical_view.starts_with(&root) {
				directories << canonical
				break
			}
		}
	}
	return directories
}
