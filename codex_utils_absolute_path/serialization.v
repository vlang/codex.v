module codex_utils_absolute_path

import encoding.utf8
import serde_json

// AbsolutePathBuf's derived serde newtype serialization delegates to native Path.
pub fn (path &AbsolutePathBuf) serialize_json() !string {
	if !utf8.validate(path.path.str, path.path.len) {
		return error('path contains invalid UTF-8 characters')
	}
	return serde_json.quote_string(&path.path)
}
