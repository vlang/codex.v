module codex_utils_absolute_path

import std_path

// Helpers for constructing absolute paths in tests.
// V keeps these inline-module helpers in the owning module to avoid a test
// import cycle; the Path/PathBuf extension traits become named borrowed functions.
// V reserves test_ filenames for test entries, so the Rust test_support module
// lives in fixtures.v while its public helper names remain unchanged.

// Creates a platform-absolute PathBuf from a Unix-style absolute test path.
//
// On Windows, `/tmp/example` maps to `C:\tmp\example`.
pub fn test_path_buf(unix_path &string) std_path.PathBuf {
	$if windows {
		mut path := 'C:\\'
		for segment in unix_path.trim_left('/').split('/') {
			if segment.len == 0 { continue }
			part := std_path.Path.new(&segment)
			base := std_path.Path.new(&path)
			joined := base.join_path(&part)
			path = joined.as_path().to_path_buf()
		}
		return std_path.PathBuf.from(path)
	} $else {
		return std_path.PathBuf.from(unix_path.clone())
	}
}

// Extension methods for converting paths into AbsolutePathBuf values in tests.
// Converts an already absolute path into an AbsolutePathBuf.
pub fn path_abs(path &std_path.Path) AbsolutePathBuf {
	return AbsolutePathBuf.from_absolute_path_checked(path) or { panic('path should already be absolute') }
}

// Extension methods for converting path buffers into AbsolutePathBuf values in tests.
// Converts an already absolute path buffer into an AbsolutePathBuf.
pub fn path_buf_abs(path &std_path.PathBuf) AbsolutePathBuf {
	view := path.as_path()
	return path_abs(&view)
}
