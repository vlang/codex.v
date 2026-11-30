module std_char

// Shared Rust char::to_lowercase adaptation, extracted without changing the
// Unicode mapping from codex_utils_fuzzy_match. The source Unicode 17 tables
// are verified against rust-lang/rust 59807616e1fa2540724bfbac14d7976d7e4a3860.

// V's one-scalar lowercase conversion cannot express Rust char::to_lowercase expansions.
// The fixed-size result represents Rust's small lowercase iterator without allocating per char.
pub struct LowercaseScalars {
pub:
	values [3]rune
	len    int
}

pub fn to_lowercase(value rune) LowercaseScalars {
	mut lo := 0
	mut hi := lowercase_mappings.len / 24
	for lo < hi {
		mid := lo + (hi - lo) / 2
		start := mid * 24
		original := unicode_hex_value(&lowercase_mappings, start, 6)
		if u32(value) < original {
			hi = mid
		} else if u32(value) > original {
			lo = mid + 1
		} else {
			mut values := [3]rune{}
			mut count := 0
			for index in 0 .. 3 {
				mapped := unicode_hex_value(&lowercase_mappings, start + (index + 1) * 6, 6)
				if mapped > 0 {
					values[count] = rune(mapped)
					count++
				}
			}
			return LowercaseScalars{ values: values, len: count }
		}
	}
	return LowercaseScalars{ values: [value, rune(0), rune(0)]!, len: 1 }
}

fn unicode_hex_value(value &string, start int, count int) u32 {
	mut result := u32(0)
	for index in start .. start + count {
		ch := (*value)[index]
		result = result << 4 | u32(if ch <= `9` { ch - `0` } else { ch - `a` + 10 })
	}
	return result
}
