module std_path

// Rust 1.95 library/std/src/path.rs::Path is a transparent borrowed OsStr.
// This Copy view retains its string owner plus byte offsets: Unix native bytes
// and Windows WTF-8 remain unchanged, including unpaired UTF-16 surrogates.
// The owner must outlive the view, matching Rust's shared path-slice lifetime.
pub struct Path {
	source &string
	start  int
	end    int
}

// Directly wraps a string slice as a Path slice.
// This is a cost-free conversion. The descriptor borrows the original owner.
pub fn Path.new(source &string) Path {
	return Path{ source: source, end: source.len }
}

// STUB: AsRef<Path> returns the same borrowed view in V's Copy-equivalent wrapper.
pub fn (path &Path) as_ref() Path {
	return *path
}

// STUB: std::path::Path::strip_prefix compares normalized components without
// resolving '..'. The returned view preserves internal separators in the remainder.
pub fn (path &Path) strip_prefix(prefix &Path) !Path {
	components := path_components(path)
	prefix_components := path_components(prefix)
	if prefix_components.len > components.len {
		return error('prefix not found')
	}
	for index in 0 .. prefix_components.len {
		left := components[index]
		right := prefix_components[index]
		if left.kind != right.kind {
			return error('prefix not found')
		}
		if left.kind == .root {
			continue
		}
		mut equal := (*path.source)[left.start..left.end] == (*prefix.source)[right.start..right.end]
		$if windows {
			if left.kind == .prefix {
				equal = windows_prefix_equal(path, &left.prefix, prefix, &right.prefix)
			}
		}
		if !equal {
			return error('prefix not found')
		}
	}
	if prefix_components.len == components.len {
		return Path{ source: path.source, start: path.end, end: path.end }
	}
	return Path{ source: path.source, start: components[prefix_components.len].start, end: components.last().end }
}

// STUB: std::path::Path::to_string_lossy returns Cow<str>. V returns an owned
// string; replacing invalid UTF-8 preserves the observed lossy conversion API.
pub fn (path &Path) to_string_lossy() string {
	mut result := []u8{}
	mut index := path.start
	for index < path.end {
		first := (*path.source)[index]
		if first < 0x80 {
			result << first
			index++
			continue
		}
		width := if first >= 0xc2 && first <= 0xdf {
			2
		} else if first >= 0xe0 && first <= 0xef {
			3
		} else if first >= 0xf0 && first <= 0xf4 {
			4
		} else {
			0
		}
		if width == 0 {
			result << [u8(0xef), 0xbf, 0xbd]
			index++
			continue
		}
		mut valid := 1
		for valid < width && index + valid < path.end {
			next := (*path.source)[index + valid]
			if next < 0x80 || next > 0xbf || (valid == 1 && ((first == 0xe0 && next < 0xa0) || (first == 0xed && next >= 0xa0) || (first == 0xf0 && next < 0x90) || (first == 0xf4 && next > 0x8f))) {
				break
			}
			valid++
		}
		if valid == width {
			for offset in 0 .. width {
				result << (*path.source)[index + offset]
			}
		} else {
			result << [u8(0xef), 0xbf, 0xbd]
		}
		index += valid
	}
	return result.bytestr()
}
