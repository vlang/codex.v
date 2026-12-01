module std_path

// Rust 1.95 library/std/src/sys/path/windows_prefix.rs and path.rs::Prefix,
// selected for Windows at 59807616e1fa2540724bfbac14d7976d7e4a3860.
// Prefixes identify drives, network shares, device namespaces, and verbatim
// paths. In verbatim path bodies '/' is not a separator and '.' is retained.
enum WindowsPrefixKind {
	none
	disk
	verbatim
	verbatim_unc
	verbatim_disk
	unc
	device
}

// Borrowed payloads are byte offsets into the original native path. The length
// field is Prefix::len; it is relative to the supplied Path view.
struct WindowsPrefix {
	kind         WindowsPrefixKind
	length       int
	first_start  int
	first_end    int
	second_start int
	second_end   int
	drive        u8
}

fn windows_prefix(path &Path) (int, bool, bool) {
	parsed := parse_windows_prefix(path)
	return parsed.length, parsed.kind != .none && parsed.kind != .disk, parsed.kind in [
		.verbatim,
		.verbatim_unc,
		.verbatim_disk,
	]
}

// PrefixComponent::eq compares parsed Prefix fields, not the marker spelling.
fn windows_prefix_equal(left_path &Path, left &WindowsPrefix, right_path &Path, right &WindowsPrefix) bool {
	if left.kind != right.kind { return false }
	if left.kind in [.disk, .verbatim_disk] { return left.drive == right.drive }
	return path_bytes_equal(left_path.source, left.first_start, left.first_end,
		right_path.source, right.first_start, right.first_end)
		&& path_bytes_equal(left_path.source, left.second_start, left.second_end,
			right_path.source, right.second_start, right.second_end)
}

fn parse_windows_prefix(path &Path) WindowsPrefix {
	// PrefixParser::<8>::get_prefix only modifies ASCII marker bytes. Original
	// OsStr payloads remain borrowed, including unpaired UTF-16 surrogates.
	mut normalized := [8]u8{}
	count := if path.end - path.start < 8 { path.end - path.start } else { 8 }
	for index in 0 .. count {
		byte := (*path.source)[path.start + index]
		normalized[index] = if byte == `/` { `\\` } else { byte }
	}
	if count >= 2 && normalized[0] == `\\` && normalized[1] == `\\` {
		// The meaning of verbatim paths can change with a different separator.
		// The raw verbatim marker itself must contain no forward slash.
		if count >= 4 && normalized[2] == `?` && normalized[3] == `\\`
			&& (*path.source)[path.start] != `/` && (*path.source)[path.start + 1] != `/`
			&& (*path.source)[path.start + 3] != `/` {
			if count >= 8 && normalized[4] == `U` && normalized[5] == `N`
				&& normalized[6] == `C` && normalized[7] == `\\` {
				// \\?\UNC\server\share
				return windows_unc_prefix(path, 8, true)
			}
			// In verbatim paths, recognize only an exact drive prefix.
			if drive := parse_windows_drive(path, path.start + 4, true) {
				return WindowsPrefix{ kind: .verbatim_disk, length: 6, first_start: path.start + 4, first_end: path.start + 5, drive: drive }
			}
			first_end := windows_next_component_end(path, path.start + 4, true)
			return WindowsPrefix{ kind: .verbatim, length: first_end - path.start, first_start: path.start + 4, first_end: first_end }
		} else if count >= 4 && normalized[2] == `.` && normalized[3] == `\\` {
			// \\.\COM42
			first_end := windows_next_component_end(path, path.start + 4, false)
			return WindowsPrefix{ kind: .device, length: first_end - path.start, first_start: path.start + 4, first_end: first_end }
		}
		return windows_unc_prefix(path, 2, false)
	}
	// A drive such as C: makes a disk prefix; otherwise there is no prefix.
	if drive := parse_windows_drive(path, path.start, false) {
		return WindowsPrefix{ kind: .disk, length: 2, first_start: path.start, first_end: path.start + 1, drive: drive }
	}
	return WindowsPrefix{}
}

// parse_drive and parse_drive_exact. DOS systems have at most 26 drive letters;
// only ASCII alphabetic bytes are accepted, and parsed drive bytes are uppercase.
fn parse_windows_drive(path &Path, start int, exact bool) ?u8 {
	if start + 2 > path.end { return none }
	if exact && start + 2 < path.end && !component_is_separator((*path.source)[start + 2], true, false) {
		return none
	}
	drive := (*path.source)[start]
	if (*path.source)[start + 1] == `:` && ((drive >= `a` && drive <= `z`) || (drive >= `A` && drive <= `Z`)) {
		return drive & u8(0xdf)
	}
	return none
}

fn windows_unc_prefix(path &Path, relative_start int, verbatim bool) WindowsPrefix {
	first_start := path.start + relative_start
	first_end := windows_next_component_end(path, first_start, verbatim)
	second_start := if first_end < path.end { first_end + 1 } else { first_end }
	second_end := windows_next_component_end(path, second_start, verbatim)
	if !verbatim && (first_end == first_start || second_end == second_start) {
		// No valid prefix beginning with \\ was recognized.
		return WindowsPrefix{}
	}
	// Prefix::len retains an empty verbatim UNC share without a separator.
	length := relative_start + first_end - first_start + if second_end > second_start {
		1 + second_end - second_start
	} else {
		0
	}
	return WindowsPrefix{
		kind:         if verbatim { .verbatim_unc } else { .unc }
		length:       length
		first_start:  first_start
		first_end:    first_end
		second_start: second_start
		second_end:   second_end
	}
}

// Parse the next component. Separators consume one byte; repeated separators
// are not skipped here. On Windows verbatim paths, '/' is not a separator.
fn windows_next_component_end(path &Path, start int, verbatim bool) int {
	mut index := start
	for index < path.end && !component_is_separator((*path.source)[index], true, verbatim) {
		index++
	}
	return index
}
