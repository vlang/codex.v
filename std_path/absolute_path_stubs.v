module std_path

// STUB: std::path::Component discriminants used by utils/absolute-path's local
// absolutizer. Component values remain borrowed views into the original path.
pub enum ComponentKind {
	prefix
	root
	cur_dir
	parent_dir
	normal
}

// STUB: std::path::Component's observed kind and borrowed OsStr payload.
pub struct Component {
pub:
	kind  ComponentKind
	value Path
}

// STUB: std::path::Path::components, reusing the existing platform-aware scanner.
pub fn (path &Path) components() []Component {
	parts := path_components(path)
	mut result := []Component{cap: parts.len}
	for part in parts {
		result << Component{
			kind:  match part.kind {
				.prefix { ComponentKind.prefix }
				.root { ComponentKind.root }
				.cur_dir { ComponentKind.cur_dir }
				.parent_dir { ComponentKind.parent_dir }
				.normal { ComponentKind.normal }
			}
			value: Path{ source: path.source, start: part.start, end: part.end }
		}
	}
	return result
}

// STUB: Component::as_os_str. RootDir uses the native main separator even when
// its original spelling was '/' on Windows or its root was implicit in a prefix.
pub fn (part &Component) as_os_string() string {
	if part.kind == .root {
		$if windows {
			return '\\'
		} $else {
			return '/'
		}
	}
	return part.value.to_path_buf()
}

// STUB: std::path::Path::has_root distinguishes drive-relative from rooted paths.
pub fn (path &Path) has_root() bool {
	$if windows {
		prefix_end, implicit_root, verbatim := windows_prefix(path)
		return implicit_root || (prefix_end < path.end - path.start
			&& path_is_separator((*path.source)[path.start + prefix_end], verbatim))
	} $else {
		return path.is_absolute()
	}
}

// STUB: Borrowed OsStr slicing used by dunce to remove a validated ASCII prefix.
pub fn (path &Path) slice_bytes(start int, end int) Path {
	assert start >= 0 && end >= start && end <= path.end - path.start
	return Path{ source: path.source, start: path.start + start, end: path.start + end }
}

// STUB: The relevant Path::join/PathBuf::push behavior, with a typed Path input
// to distinguish it from the pre-existing string-argument join adapter.
pub fn (base &Path) join_path(path &Path) PathBuf {
	child := path.to_path_buf()
	parent := base.to_path_buf()
	$if windows {
		child_prefix, _, _ := windows_prefix(path)
		base_prefix, _, base_verbatim := windows_prefix(base)
		if child_prefix > 0 {
			return PathBuf.from(child)
		}
		if path.has_root() {
			return PathBuf.from(parent[..base_prefix] + child)
		}
		if parent.len == 0 { return PathBuf.from(child) }
		// A bare drive prefix joins without a separator: C: + file is C:file.
		bare_drive := base_prefix == parent.len && base_prefix == 2
		if bare_drive || path_is_separator(parent[parent.len - 1], base_verbatim) {
			return PathBuf.from(parent + child)
		}
		return PathBuf.from(parent + '\\' + child)
	} $else {
		if path.is_absolute() || parent.len == 0 { return PathBuf.from(child) }
		if parent.ends_with('/') { return PathBuf.from(parent + child) }
		return PathBuf.from(parent + '/' + child)
	}
}

// STUB: Prefix::VerbatimDisk is the only namespace dunce may safely simplify.
pub fn (path &Path) has_verbatim_disk_prefix() bool {
	$if windows {
		return parse_windows_prefix(path).kind == .verbatim_disk
	}
	return false
}

// STUB: Path's total ordering compares parsed components, including normalized
// Windows drive prefixes, rather than raw separator spelling.
pub fn (path &Path) compare(other &Path) int {
	left := path_components(path)
	right := path_components(other)
	limit := if left.len < right.len { left.len } else { right.len }
	for index in 0 .. limit {
		if left[index].kind != right[index].kind {
			return if int(left[index].kind) < int(right[index].kind) { -1 } else { 1 }
		}
		if left[index].kind == .root { continue }
		$if windows {
			if left[index].kind == .prefix {
				order := compare_windows_prefix(path, &left[index].prefix, other, &right[index].prefix)
				if order != 0 { return order }
				continue
			}
		}
		a := (*path.source)[left[index].start..left[index].end]
		b := (*other.source)[right[index].start..right[index].end]
		if a != b { return if a < b { -1 } else { 1 } }
	}
	return if left.len == right.len {
		0
	} else if left.len < right.len {
		-1
	} else {
		1
	}
}

// STUB: Prefix's derived Ord follows Rust's enum declaration order.
fn windows_prefix_order(kind WindowsPrefixKind) int {
	return match kind {
		.verbatim { 0 }
		.verbatim_unc { 1 }
		.verbatim_disk { 2 }
		.device { 3 }
		.unc { 4 }
		.disk { 5 }
		.none { -1 }
	}
}

// STUB: Prefix payload comparison uses folded drive letters and native path bytes.
fn compare_windows_prefix(left_path &Path, left &WindowsPrefix, right_path &Path, right &WindowsPrefix) int {
	if left.kind != right.kind {
		return if windows_prefix_order(left.kind) < windows_prefix_order(right.kind) {
			-1
		} else {
			1
		}
	}
	a := (*left_path.source)[left.first_start..left.first_end]
	b := (*right_path.source)[right.first_start..right.first_end]
	if left.kind in [.disk, .verbatim_disk] {
		x := a[0] & u8(0xdf)
		y := b[0] & u8(0xdf)
		return if x == y {
			0
		} else if x < y {
			-1
		} else {
			1
		}
	}
	if a != b { return if a < b { -1 } else { 1 } }
	x := (*left_path.source)[left.second_start..left.second_end]
	y := (*right_path.source)[right.second_start..right.second_end]
	return if x == y {
		0
	} else if x < y {
		-1
	} else {
		1
	}
}
