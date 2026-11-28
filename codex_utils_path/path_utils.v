// Path normalization, symlink resolution, and atomic writes shared across Codex crates.
module codex_utils_path

import codex_utils_absolute_path
import dunce
import std_fs
import std_io
import std_path
import tempfile

pub fn normalize_for_path_comparison(path &std_path.Path) !std_path.PathBuf {
	owned := std_path.PathBuf.from(path.to_path_buf())
	canonical := owned.canonicalize()!
	return normalize_for_wsl(canonical)
}

// Compare paths after applying Codex's filesystem normalization.
//
// If either path cannot be normalized, this falls back to direct path equality.
pub fn paths_match_after_normalization(left &std_path.Path, right &std_path.Path) bool {
	left_result := normalize_for_path_comparison(left) or {
		// Rust evaluates both tuple elements even when the first one fails.
		normalize_for_path_comparison(right) or {}
		return left.equals(right)
	}
	right_result := normalize_for_path_comparison(right) or { return left.equals(right) }
	return left_result.equals(&right_result)
}

pub fn normalize_for_native_workdir(path &std_path.Path) std_path.PathBuf {
	return normalize_for_native_workdir_with_flag(std_path.PathBuf.from(path.to_path_buf()),
		$if windows { true } $else { false })
}

pub struct SymlinkWritePaths {
pub:
	read_path  ?std_path.PathBuf
	write_path std_path.PathBuf
}

// Resolve the final filesystem target for path while retaining a safe write path.
//
// This follows symlink chains (including relative symlink targets) until it reaches a
// non-symlink path. If the chain cycles or any metadata/link resolution fails, it
// returns read_path: None and uses the original absolute path as write_path.
// There is no fixed max-resolution count; cycles are detected via a visited set.
pub fn resolve_symlink_write_paths(path &std_path.Path) !SymlinkWritePaths {
	root := if absolute := codex_utils_absolute_path.AbsolutePathBuf.from_absolute_path(path) {
		absolute.into_path_buf()
	} else {
		std_path.PathBuf.from(path.to_path_buf())
	}
	mut current := root.clone()
	// PathBuf equality is component-based. The root and subsequent absolute paths
	// are normalized by AbsolutePathBuf, so their owned bytes form the same keys.
	mut visited := map[string]bool{}
	// Follow symlink chains while guarding against cycles.
	for {
		view := current.as_path()
		meta := std_fs.symlink_metadata(&view) or {
			if err is std_io.Error && err.kind() == .not_found {
				return SymlinkWritePaths{ read_path: current.clone(), write_path: current }
			}
			return SymlinkWritePaths{ read_path: none, write_path: root }
		}
		if !meta.file_type().is_symlink() {
			return SymlinkWritePaths{ read_path: current.clone(), write_path: current }
		}
		// If we've already seen this path, the chain cycles.
		key := view.to_path_buf()
		if key in visited {
			return SymlinkWritePaths{ read_path: none, write_path: root }
		}
		visited[key] = true
		target := std_fs.read_link(&view) or {
			return SymlinkWritePaths{ read_path: none, write_path: root }
		}
		target_view := target.as_path()
		next := if target_view.is_absolute() {
			absolute := codex_utils_absolute_path.AbsolutePathBuf.from_absolute_path(&target_view) or {
				return SymlinkWritePaths{ read_path: none, write_path: root }
			}
			absolute.into_path_buf()
		} else if parent := view.parent() {
			absolute := codex_utils_absolute_path.AbsolutePathBuf.resolve_path_against_base(&target_view, &parent)
			absolute.into_path_buf()
		} else {
			return SymlinkWritePaths{ read_path: none, write_path: root }
		}
		current = next
	}
	return error('unreachable symlink resolution state')
}

pub fn write_atomically(write_path &std_path.Path, contents &string) ! {
	parent := write_path.parent() or {
		return std_io.Error.new(.invalid_input,
			'path ${write_path.to_string_lossy()} has no parent directory')
	}
	std_fs.create_dir_all(&parent)!
	mut tmp := tempfile.NamedTempFile.new_in(&parent)!
	// V has no Drop trait; explicit cleanup preserves NamedTempFile's RAII on
	// every write/persist error and releases its file after successful persistence.
	defer { tmp.close() }
	tmp.write_all(contents)!
	tmp.persist(write_path)!
}

fn normalize_for_wsl(path std_path.PathBuf) std_path.PathBuf {
	return normalize_for_wsl_with_flag(path, is_wsl())
}

fn normalize_for_native_workdir_with_flag(path std_path.PathBuf, is_windows bool) std_path.PathBuf {
	if is_windows {
		view := path.as_path()
		simplified := dunce.simplified(&view)
		return std_path.PathBuf.from(simplified.to_path_buf())
	}
	return path
}

fn normalize_for_wsl_with_flag(path std_path.PathBuf, wsl bool) std_path.PathBuf {
	if !wsl {
		return path
	}
	view := path.as_path()
	if !is_wsl_case_insensitive_path(&view) {
		return path
	}
	return lower_ascii_path(path)
}

fn is_wsl_case_insensitive_path(path &std_path.Path) bool {
	$if linux {
		components := path.components()
		if components.len < 3 || components[0].kind != .root
			|| components[1].kind != .normal || components[2].kind != .normal {
			return false
		}
		mnt := components[1].as_os_string().bytes()
		expected := 'mnt'.bytes()
		if !ascii_eq_ignore_case(&mnt, &expected) {
			return false
		}
		drive := components[2].as_os_string()
		return drive.len == 1 && drive[0].is_letter()
	} $else {
		return false
	}
}

fn ascii_eq_ignore_case(left &[]u8, right &[]u8) bool {
	if left.len != right.len {
		return false
	}
	for index in 0 .. left.len {
		lhs := (*left)[index]
		lowered := if lhs >= 65 && lhs <= 90 { lhs + u8(32) } else { lhs }
		if lowered != (*right)[index] {
			return false
		}
	}
	return true
}

fn lower_ascii_path(path std_path.PathBuf) std_path.PathBuf {
	$if linux {
		// WSL mounts Windows drives under /mnt/<drive>, which are case-insensitive.
		view := path.as_path()
		bytes := view.to_path_buf()
		mut lowered := []u8{cap: bytes.len}
		for byte in bytes {
			lowered << if byte >= 65 && byte <= 90 { byte + u8(32) } else { byte }
		}
		return std_path.PathBuf.from(lowered.bytestr())
	} $else {
		return path
	}
}
