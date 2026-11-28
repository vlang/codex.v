module codex_utils_home_dir

import codex_utils_absolute_path
import dirs
import encoding.utf8
import os
import std_fmt
import std_fs
import std_io
import std_path

// A borrowed wrapper preserves Rust's Option<&str> without consuming the environment string.
struct CodexHomeEnvironment {
	has_value bool
	value     &string = unsafe { nil }
}

fn CodexHomeEnvironment.some(value &string) CodexHomeEnvironment {
	return CodexHomeEnvironment{ has_value: true, value: value }
}

/// Returns the path to the Codex configuration directory, which can be
/// specified by the `CODEX_HOME` environment variable. If not set, defaults to
/// `~/.codex`.
///
/// - If `CODEX_HOME` is set, the value must exist and be a directory. The
///   value will be canonicalized and this function will return an error otherwise.
/// - If `CODEX_HOME` is not set, this function does not verify that the
///   directory exists.
pub fn find_codex_home() !codex_utils_absolute_path.AbsolutePathBuf {
	$if test {
		// Retain the one-shot transport fixture only in test builds; production has no mutable override.
		if session_queue_home_override_ready() {
			return take_session_queue_home_override()
		}
	}
	codex_home_env := os.getenv('CODEX_HOME')
	// Rust env::var rejects non-Unicode values and the source filters empty strings.
	if codex_home_env.len > 0 && utf8.validate(codex_home_env.str, codex_home_env.len) {
		return find_codex_home_from_env(CodexHomeEnvironment.some(&codex_home_env))
	}
	return find_codex_home_from_env(CodexHomeEnvironment{})
}

fn find_codex_home_from_env(codex_home_env CodexHomeEnvironment) !codex_utils_absolute_path.AbsolutePathBuf {
	// Honor the `CODEX_HOME` environment variable when it is set to allow users
	// (and tests) to override the default location.
	if codex_home_env.has_value {
		value := codex_home_env.value
		path := std_path.PathBuf.from(value.clone())
		view := path.as_path()
		metadata := std_fs.metadata(&view) or {
			kind := if err is std_io.Error { err.kind() } else { std_io.ErrorKind.other }
			if kind == .not_found {
				return std_io.Error.new(.not_found, 'CODEX_HOME points to ${std_fmt.debug_string(value)}, but that path does not exist')
			}
			return std_io.Error.new(kind, 'failed to read CODEX_HOME ${std_fmt.debug_string(value)}: ${err}')
		}
		if !metadata.is_dir() {
			return std_io.Error.new(.invalid_input, 'CODEX_HOME points to ${std_fmt.debug_string(value)}, but that path is not a directory')
		}
		canonical := path.canonicalize() or {
			kind := if err is std_io.Error { err.kind() } else { std_io.ErrorKind.other }
			return std_io.Error.new(kind, 'failed to canonicalize CODEX_HOME ${std_fmt.debug_string(value)}: ${err}')
		}
		canonical_view := canonical.as_path()
		canonical_bytes := canonical_view.to_path_buf()
		return codex_utils_absolute_path.from_absolute_path(&canonical_bytes)
	}
	home := dirs.home_dir() or {
		return std_io.Error.new(.not_found, 'Could not find home directory')
	}
	path := os.join_path(home, '.codex')
	return codex_utils_absolute_path.from_absolute_path(&path)
}
