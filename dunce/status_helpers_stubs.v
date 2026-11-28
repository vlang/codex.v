module dunce

import std_path
import encoding.utf8

// STUB: dunce 1.0.5's borrowed simplified API. The observed Windows conversion
// follows the dependency's filename, reserved-name and UTF-16 length checks;
// its full documentation/schema surface is outside utils/absolute-path.
pub fn simplified(path &std_path.Path) std_path.Path {
	if is_safe_to_strip_unc(path) {
		bytes := path.to_path_buf()
		return path.slice_bytes(4, bytes.len)
	}
	return *path
}

// STUB: dunce::canonicalize delegates to strict std::fs::canonicalize and only
// removes a Windows verbatim disk prefix when the resulting DOS path is equivalent.
pub fn canonicalize(path &std_path.Path) !std_path.PathBuf {
	input := std_path.PathBuf.from(path.to_path_buf())
	canonical := input.canonicalize()!
	view := canonical.as_path()
	if is_safe_to_strip_unc(&view) {
		bytes := view.to_path_buf()
		shortened := view.slice_bytes(4, bytes.len)
		return std_path.PathBuf.from(shortened.to_path_buf())
	}
	return canonical
}

// STUB: dunce's windows_char_len counts UTF-16 code units, not UTF-8 bytes.
fn windows_char_len(value &string) int {
	mut count := 0
	for character in value.runes_iterator() { count += if character > 0xffff { 2 } else { 1 } }
	return count
}

// STUB: dunce's DOS filename restrictions, preserving its Unicode length limits.
fn is_valid_filename(value &string) bool {
	if value.len > 255 && windows_char_len(value) > 255 { return false }
	if !utf8.validate(value.str, value.len) || value.len == 0 { return false }
	for byte in *value {
		if byte <= 31 || byte in [`<`, `>`, `:`, `"`, `/`, `\\`, `|`, `?`, `*`] { return false }
	}
	return (*value)[value.len - 1] !in [` `, `.`]
}

// STUB: dunce's reserved DOS device stems, also reserved with extensions.
const reserved_names = ['AUX', 'NUL', 'PRN', 'CON', 'COM1', 'COM2', 'COM3', 'COM4', 'COM5', 'COM6',
	'COM7', 'COM8', 'COM9', 'LPT1', 'LPT2', 'LPT3', 'LPT4', 'LPT5', 'LPT6', 'LPT7', 'LPT8', 'LPT9']

// STUB: Path::file_stem plus dunce's right-trimmed ASCII-insensitive device check.
fn is_reserved(value &string) bool {
	last_dot := value.last_index('.') or { value.len }
	// Keep the source's borrowed stem as byte bounds: selecting a borrowed
	// string in an if-expression makes V ownership treat that alias as owned.
	mut end := if last_dot == 0 { value.len } else { last_dot }
	for end > 0 && (*value)[end - 1] in [` `, `.`] { end-- }
	if end > 4 { return false }
	for reserved in reserved_names {
		if reserved.len != end { continue }
		mut equal := true
		for index in 0 .. end {
			byte := (*value)[index]
			upper := if byte >= `a` && byte <= `z` { byte - 32 } else { byte }
			if upper != reserved[index] {
				equal = false
				break
			}
		}
		if equal { return true }
	}
	return false
}

// STUB: dunce only simplifies verbatim disk paths; UNC/device paths remain intact.
fn is_safe_to_strip_unc(path &std_path.Path) bool {
	$if !windows {
		return false
	}
	if !path.has_verbatim_disk_prefix() { return false }
	components := path.components()
	for index in 1 .. components.len {
		part := &components[index]
		match part.kind {
			.root {}
			.normal {
				name := part.value.to_path_buf()
				if !is_valid_filename(&name) || is_reserved(&name) { return false }
			}
			else { return false }
		}
	}
	bytes := path.to_path_buf()
	if !utf8.validate(bytes.str, bytes.len) { return false }
	return !(bytes.len > 260 && windows_char_len(&bytes) > 260)
}
