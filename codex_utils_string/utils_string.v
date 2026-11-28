module codex_utils_string

import strings

// Truncate a string to a byte budget at a char boundary (prefix).
// V cannot return Rust's borrowed string slice; the result owns its bytes.
@[inline]
pub fn take_bytes_at_char_boundary(s &string, maxb usize) string {
	if usize(s.len) <= maxb {
		return s.clone()
	}
	mut last_ok := 0
	for ch in s.runes() {
		next := last_ok + utf8_width(ch)
		if usize(next) > maxb {
			break
		}
		last_ok = next
	}
	return (*s)[..last_ok].clone()
}

// Sanitize a tag value to comply with metric tag validation rules:
// only ASCII alphanumeric, '.', '_', '-', and '/' are allowed.
pub fn sanitize_metric_tag_value(value &string) string {
	max_len := 256
	mut sanitized := strings.new_builder(value.len)
	for ch in value.runes() {
		if ch <= 127 && (u8(ch).is_alnum() || ch in [rune(46), 95, 45, 47]) {
			sanitized.write_u8(u8(ch))
		} else {
			sanitized.write_u8(95)
		}
	}
	text := sanitized.str()
	trimmed := text.trim('_')
	mut contains_alphanumeric := false
	for ch in trimmed {
		if ch.is_alnum() {
			contains_alphanumeric = true
			break
		}
	}
	if trimmed.len == 0 || !contains_alphanumeric {
		return 'unspecified'
	}
	if trimmed.len <= max_len {
		return trimmed.clone()
	}
	return trimmed[..max_len].clone()
}

// Find all UUIDs in a string.
pub fn find_uuids(s &string) []string {
	// The source's fixed regex is safe to compile thanks to its tests. Its
	// ASCII-only 8-4-4-4-12 pattern is matched directly here, with identical
	// leftmost, non-overlapping matches and no surrounding word-boundary rule.
	mut result := []string{}
	mut start := 0
	for start <= s.len - 36 {
		mut matched := true
		for offset in 0 .. 36 {
			ch := (*s)[start + offset]
			if offset in [8, 13, 18, 23] {
				if ch != 45 {
					matched = false
					break
				}
			} else if !ch.is_hex_digit() {
				matched = false
				break
			}
		}
		if matched {
			result << (*s)[start..start + 36].clone()
			start += 36
		} else {
			start++
		}
	}
	return result
}

// Convert a markdown-style #L.. location suffix into a terminal-friendly
// :line[:column][-line[:column]] suffix.
pub fn normalize_markdown_hash_location_suffix(suffix &string) ?string {
	if !suffix.starts_with('#') {
		return none
	}
	fragment := (*suffix)[1..]
	range := fragment.index('-') or { fragment.len }
	start := fragment[..range]
	start_point := parse_markdown_hash_location_point(&start) or { return none }
	mut normalized := ':${start_point.line}'
	if column := start_point.column {
		normalized += ':${column}'
	}
	if range < fragment.len {
		end := fragment[range + 1..]
		end_point := parse_markdown_hash_location_point(&end) or { return none }
		normalized += '-${end_point.line}'
		if column := end_point.column {
			normalized += ':${column}'
		}
	}
	return normalized
}

// V owns the slices in Rust's (&str, Option<&str>) return tuple. A struct also
// avoids applying the outer option separately to members of a V return tuple.
struct MarkdownHashLocationPoint {
	line   string
	column ?string
}

fn parse_markdown_hash_location_point(point &string) ?MarkdownHashLocationPoint {
	if !point.starts_with('L') {
		return none
	}
	text := (*point)[1..]
	column := text.index('C') or {
		return MarkdownHashLocationPoint{ line: text.clone() }
	}
	return MarkdownHashLocationPoint{
		line:   text[..column].clone()
		column: text[column + 1..].clone()
	}
}

// Rust char::len_utf8 for the valid Unicode scalar values in a Rust str.
fn utf8_width(ch rune) int {
	if ch < 0x80 {
		return 1
	}
	if ch < 0x800 {
		return 2
	}
	if ch < 0x10000 {
		return 3
	}
	return 4
}
