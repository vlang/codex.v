// Functions for environment detection that need to be shared across crates.
module codex_utils_path

import os
import std_fs
import std_path

// Returns true if the current process is running under Windows Subsystem for Linux.
pub fn is_wsl() bool {
	$if linux {
		if os.getenv_opt('WSL_DISTRO_NAME') != none {
			return true
		}
		version_file := '/proc/version'
		version_path := std_path.Path.new(&version_file)
		version := std_fs.read_to_string(&version_path) or { return false }
		return version.to_lower().contains('microsoft')
	} $else {
		return false
	}
}
