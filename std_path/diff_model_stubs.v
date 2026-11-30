module std_path

import encoding.utf8
import serde_json
import std_ffi

// Selected Rust 1.95 library/std/src/path.rs surface at
// 59807616e1fa2540724bfbac14d7976d7e4a3860. PathBuf owns an OsString; the
// existing V byte owner stores the same Unix bytes or Windows WTF-8 encoding.
// It does not normalize separators, validate Unicode, or resolve a path.
pub struct PathBuf {
	bytes string
}

// Converts a String into a PathBuf.
// This conversion does not allocate or copy memory.
pub fn PathBuf.from(bytes string) PathBuf {
	return PathBuf.from_os_string(std_ffi.OsString.from(bytes))
}

// Converts an OsString into a PathBuf.
// This conversion does not allocate or copy memory.
pub fn PathBuf.from_os_string(value std_ffi.OsString) PathBuf {
	return PathBuf{ bytes: value.bytes }
}

// Coerces to a Path slice. Its owner must outlive this borrowed view.
pub fn (path &PathBuf) as_path() Path {
	return Path.new(&path.bytes)
}

// PathBuf::clone delegates to its owned OsString buffer's Clone.
pub fn (path &PathBuf) clone() PathBuf {
	return PathBuf{ bytes: path.bytes.clone() }
}

// PathBuf and Path PartialEq both compare their Components iterators.
pub fn (path &PathBuf) equals(other &PathBuf) bool {
	left := path.as_path()
	right := other.as_path()
	return left.equals(&right)
}

// Serde 1.0.228 serde_core/src/ser/impls.rs::Serialize for PathBuf delegates
// through Path to its optional UTF-8 view. Specializing that borrowed view to
// this whole buffer avoids an intermediate owned string in V. Invalid Unix
// bytes and Windows lone surrogates return the source serialization error.
pub fn (path &PathBuf) serialize_json() !string {
	if !utf8.validate(path.bytes.str, path.bytes.len) {
		return error('path contains invalid UTF-8 characters')
	}
	return serde_json.quote_string(&path.bytes)
}
