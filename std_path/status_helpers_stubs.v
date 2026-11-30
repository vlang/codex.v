module std_path

// STUB: std::path::Path::parent returns a borrowed lexical parent. The existing
// component scanner preserves leading '.', root, prefix and '..' semantics.
pub fn (path &Path) parent() ?Path {
	components := path_components(path)
	if components.len == 0 || components.last().kind in [.root, .prefix] {
		return none
	}
	if components.len == 1 {
		return Path{ source: path.source, start: path.start, end: path.start }
	}
	return Path{ source: path.source, start: path.start, end: components[components.len - 2].end }
}

// STUB: std::path::Path::file_name returns borrowed OsStr. V returns an owned,
// lossy UTF-8 string at the caller's source to_string_lossy().to_string() boundary.
pub fn (path &Path) file_name() ?string {
	components := path_components(path)
	if components.len == 0 || components.last().kind != .normal {
		return none
	}
	component := components.last()
	view := Path{ source: path.source, start: component.start, end: component.end }
	return view.to_string_lossy()
}
