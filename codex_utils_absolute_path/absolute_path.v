module codex_utils_absolute_path

import dirs
import dunce
import encoding.utf8
import std_io
import std_path

// A path that is guaranteed to be absolute and normalized (though it is not
// guaranteed to be canonicalized or exist on the filesystem).
//
// IMPORTANT: When deserializing an `AbsolutePathBuf`, a base path must be set
// using AbsolutePathBufGuard.new. If no base path is set, the
// deserialization will fail unless the path being deserialized is already
// absolute.
pub struct AbsolutePathBuf {
pub:
	// Native path storage remains public for existing translated protocol structs.
	// Constructors enforce the source invariant; Unix paths retain arbitrary bytes.
	path string
}

fn maybe_expand_home_directory(path &std_path.Path) string {
	bytes := path.to_path_buf()
	if utf8.validate(bytes.str, bytes.len) && bytes.starts_with('~') {
		home := absolute_path_home() or { dirs.home_dir() or { return bytes } }
		rest := bytes[1..]
		if rest.len == 0 { return home }
		if rest.starts_with('/') {
			child := rest.trim_left('/')
			home_path := std_path.Path.new(&home)
			child_path := std_path.Path.new(&child)
			joined := home_path.join_path(&child_path)
			view := joined.as_path()
			return view.to_path_buf()
		}
		$if windows {
			if rest.starts_with('\\') {
				child := rest.trim_left('\\')
				home_path := std_path.Path.new(&home)
				child_path := std_path.Path.new(&child)
				joined := home_path.join_path(&child_path)
				view := joined.as_path()
				return view.to_path_buf()
			}
		}
	}
	return bytes
}

pub fn AbsolutePathBuf.resolve_path_against_base(path &std_path.Path, base &std_path.Path) AbsolutePathBuf {
	expanded := maybe_expand_home_directory(path)
	expanded_view := std_path.Path.new(&expanded)
	normalized := normalize_path_for_platform(&expanded_view)
	normalized_base := normalize_path_for_platform(base)
	return AbsolutePathBuf{ path: absolutize_from(&normalized, &normalized_base) }
}

pub fn AbsolutePathBuf.from_absolute_path(path &std_path.Path) !AbsolutePathBuf {
	expanded := maybe_expand_home_directory(path)
	expanded_view := std_path.Path.new(&expanded)
	normalized := normalize_path_for_platform(&expanded_view)
	return AbsolutePathBuf{ path: absolutize(&normalized)! }
}

pub fn AbsolutePathBuf.from_absolute_path_checked(path &std_path.Path) !AbsolutePathBuf {
	expanded := maybe_expand_home_directory(path)
	expanded_view := std_path.Path.new(&expanded)
	normalized := normalize_path_for_platform(&expanded_view)
	normalized_view := std_path.Path.new(&normalized)
	if !normalized_view.is_absolute() {
		return std_io.Error.new(.invalid_input, 'path is not absolute: ${path.to_string_lossy()}')
	}
	root := '/'
	return AbsolutePathBuf{ path: absolutize_from(&normalized, &root) }
}

pub fn AbsolutePathBuf.current_dir() !AbsolutePathBuf {
	cwd := std_path.current_dir()!
	view := cwd.as_path()
	return AbsolutePathBuf.from_absolute_path(&view)
}

// Construct an absolute path from `path`, resolving relative paths against
// the process current working directory.
// The owned string signature preserves existing translated callers; from_path
// supplies the corresponding borrowed Path conversion.
pub fn AbsolutePathBuf.relative_to_current_dir(path string) !AbsolutePathBuf {
	cwd := std_path.current_dir()!
	base := cwd.as_path()
	view := std_path.Path.new(&path)
	return AbsolutePathBuf.resolve_path_against_base(&view, &base)
}

pub fn (path &AbsolutePathBuf) join(child &string) AbsolutePathBuf {
	return resolve_path_against_base(child, &path.path)
}

pub fn (path &AbsolutePathBuf) canonicalize() !AbsolutePathBuf {
	view := path.as_path()
	canonical := dunce.canonicalize(&view)!
	canonical_view := canonical.as_path()
	return AbsolutePathBuf{ path: canonical_view.to_path_buf() }
}

pub fn (path &AbsolutePathBuf) parent() ?AbsolutePathBuf {
	view := path.as_path()
	parent := view.parent() or { return none }
	assert parent.is_absolute(), 'parent of AbsolutePathBuf must be absolute'
	return AbsolutePathBuf{ path: parent.to_path_buf() }
}

// Rust's borrowed impl Iterator becomes a V iterator over borrowed path views;
// each next() allocates only the owned AbsolutePathBuf yielded by the source.
pub struct AbsolutePathAncestors {
mut:
	next_path ?std_path.Path
}

pub fn (path &AbsolutePathBuf) ancestors() AbsolutePathAncestors {
	return AbsolutePathAncestors{ next_path: path.as_path() }
}

pub fn (mut ancestors AbsolutePathAncestors) next() ?AbsolutePathBuf {
	current := ancestors.next_path or { return none }
	assert current.is_absolute(), 'ancestor of AbsolutePathBuf must be absolute'
	ancestors.next_path = current.parent()
	return AbsolutePathBuf{ path: current.to_path_buf() }
}

pub fn (path &AbsolutePathBuf) as_path() std_path.Path {
	return std_path.Path.new(&path.path)
}

pub fn (path AbsolutePathBuf) into_path_buf() std_path.PathBuf {
	return std_path.PathBuf.from(path.path)
}

pub fn (path &AbsolutePathBuf) to_path_buf() std_path.PathBuf {
	return std_path.PathBuf.from(path.path.clone())
}

// V has no Cow<str> or borrowed Display return; both borrow their owner and
// return an owned lossy UTF-8 string at the display boundary.
pub fn (path &AbsolutePathBuf) to_string_lossy() string {
	view := path.as_path()
	return view.to_string_lossy()
}

pub fn (path &AbsolutePathBuf) display() string {
	return path.to_string_lossy()
}

fn normalize_path_for_platform(path &std_path.Path) string {
	bytes := path.to_path_buf()
	$if windows {
		if utf8.validate(bytes.str, bytes.len) {
			if normalized := normalize_windows_device_path(&bytes) { return normalized }
		}
	}
	// The source borrows Cow<Path> here; V returns the owned bytes needed by its
	// lexical absolutizer because it has no lifetime-carrying Cow equivalent.
	return bytes
}

// Normalizes Windows drive and UNC namespace aliases on any host.
pub fn normalize_windows_device_path(path &string) ?string {
	if path.starts_with('\\\\?\\UNC\\') || path.starts_with('\\\\.\\UNC\\') {
		return '\\\\' + (*path)[8..]
	}
	if path.starts_with('\\\\?\\') || path.starts_with('\\\\.\\') {
		rest := (*path)[4..]
		if is_windows_drive_absolute_path(&rest) { return rest.clone() }
	}
	return none
}

fn is_windows_drive_absolute_path(path &string) bool {
	return path.len >= 3 && (((*path)[0] >= `a` && (*path)[0] <= `z`)
		|| ((*path)[0] >= `A` && (*path)[0] <= `Z`)) && (*path)[1] == `:`
		&& (*path)[2] in [`\\`, `/`]
}

// Canonicalize a path when possible, but preserve the logical absolute path
// whenever canonicalization would rewrite it through a nested symlink.
//
// Top-level system aliases such as macOS `/var -> /private/var` still remain
// canonicalized so existing runtime expectations around those paths stay
// stable. If the full path cannot be canonicalized, this returns the logical
// absolute path; use canonicalize_existing_preserving_symlinks for paths
// that must exist.
pub fn canonicalize_preserving_symlinks(path &std_path.Path) !std_path.PathBuf {
	logical := AbsolutePathBuf.from_absolute_path(path)!.into_path_buf()
	logical_view := logical.as_path()
	preserve := should_preserve_logical_path(&logical_view)
	canonical := dunce.canonicalize(path) or { return logical }
	if preserve && !canonical.equals(&logical) { return logical }
	return canonical
}

// Canonicalize an existing path while preserving the logical absolute path
// whenever canonicalization would rewrite it through a nested symlink.
//
// Unlike canonicalize_preserving_symlinks, canonicalization failures are
// propagated so callers can reject invalid working directories early.
pub fn canonicalize_existing_preserving_symlinks(path &std_path.Path) !std_path.PathBuf {
	logical := AbsolutePathBuf.from_absolute_path(path)!.into_path_buf()
	canonical := dunce.canonicalize(path)!
	logical_view := logical.as_path()
	if should_preserve_logical_path(&logical_view) && !canonical.equals(&logical) { return logical }
	return canonical
}

fn should_preserve_logical_path(logical &std_path.Path) bool {
	mut current := ?std_path.Path(*logical)
	for {
		ancestor := current or { return false }
		is_symlink := ancestor.symlink_metadata_is_symlink() or { false }
		if is_symlink {
			if parent := ancestor.parent() {
				if _ := parent.parent() { return true }
			}
		}
		current = ancestor.parent()
	}
	return false
}

// AsRef<Path> and Deref<Target=Path> both return the same borrowed view in V.
pub fn (path &AbsolutePathBuf) as_ref() std_path.Path { return path.as_path() }

pub fn (path &AbsolutePathBuf) deref() std_path.Path { return path.as_path() }

// Rust's TryFrom variants share construction while retaining ownership direction.
pub fn AbsolutePathBuf.from_path(path &std_path.Path) !AbsolutePathBuf {
	return AbsolutePathBuf.from_absolute_path(path)
}

pub fn AbsolutePathBuf.from_path_buf(path std_path.PathBuf) !AbsolutePathBuf {
	view := path.as_path()
	return AbsolutePathBuf.from_absolute_path(&view)
}

pub fn AbsolutePathBuf.from_str(path &string) !AbsolutePathBuf { return from_absolute_path(path) }

pub fn AbsolutePathBuf.from_string(path string) !AbsolutePathBuf {
	return from_absolute_path(&path)
}

// Borrowed-string compatibility adapters for the crate's pre-existing callers.
pub fn from_absolute_path(path &string) !AbsolutePathBuf {
	view := std_path.Path.new(path)
	return AbsolutePathBuf.from_absolute_path(&view)
}

pub fn resolve_path_against_base(path &string, base &string) AbsolutePathBuf {
	view := std_path.Path.new(path)
	base_view := std_path.Path.new(base)
	return AbsolutePathBuf.resolve_path_against_base(&view, &base_view)
}

pub fn from_absolute_path_checked(path &string) !AbsolutePathBuf {
	view := std_path.Path.new(path)
	return AbsolutePathBuf.from_absolute_path_checked(&view)
}

// Rust derives Clone; the copy owns independent native path bytes.
pub fn (path &AbsolutePathBuf) clone() AbsolutePathBuf {
	return AbsolutePathBuf{ path: path.path.clone() }
}

pub fn (path &AbsolutePathBuf) str() string { return path.display() }

// Methods reached through Rust's Deref<Path>, forwarded to the shared Path owner.
pub fn (path &AbsolutePathBuf) is_file() bool {
	view := path.as_path()
	return view.is_file()
}

pub fn (path &AbsolutePathBuf) is_dir() bool {
	view := path.as_path()
	return view.is_dir()
}

pub fn (path &AbsolutePathBuf) file_name() ?string {
	view := path.as_path()
	return view.file_name()
}

pub fn (path &AbsolutePathBuf) starts_with(base &std_path.Path) bool {
	view := path.as_path()
	return view.starts_with(base)
}

pub fn (path &AbsolutePathBuf) equals(other &AbsolutePathBuf) bool {
	left := path.as_path()
	right := other.as_path()
	return left.equals(&right)
}

// Derived Eq/PartialEq and Ord/PartialOrd delegate to Path's component semantics.
pub fn (path &AbsolutePathBuf) == (other &AbsolutePathBuf) bool {
	return path.equals(other)
}

pub fn (path &AbsolutePathBuf) < (other &AbsolutePathBuf) bool {
	left := path.as_path()
	right := other.as_path()
	return left.compare(&right) < 0
}
