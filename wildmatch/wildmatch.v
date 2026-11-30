// Match strings against a simple wildcard pattern.
// Tests a wildcard pattern `p` against an input string `s`. Returns true only when `p` matches the entirety of `s`.
//
// See also the example described on [wikipedia](https://en.wikipedia.org/wiki/Matching_wildcards) for matching wildcards.
//
// No escape characters are defined.
//
// - `?` matches exactly one occurrence of any character.
// - `*` matches arbitrary many (including zero) occurrences of any character.
//
// Examples matching wildcards:
// ```v
// cat := 'cat'
// cot := 'cot'
// dog_cat_dog := 'dog_cat_dog'
// contains_cat := '*cat*'
// single_character := 'c?t'
// assert WildMatch.new(&cat).matches(&cat)
// assert WildMatch.new(&contains_cat).matches(&dog_cat_dog)
// assert WildMatch.new(&single_character).matches(&cat)
// assert WildMatch.new(&single_character).matches(&cot)
// ```
// Examples not matching wildcards:
// ```v
// cat := 'cat'
// dog := 'dog'
// ends_in_d := '*d'
// four_characters := '????'
// one_character := '?'
// assert !WildMatch.new(&dog).matches(&cat)
// assert !WildMatch.new(&ends_in_d).matches(&cat)
// assert !WildMatch.new(&four_characters).matches(&cat)
// assert !WildMatch.new(&one_character).matches(&cat)
// ```
//
// You can specify custom `rune` values for the single and multi-character
// wildcards. For example, to use `%` as the multi-character wildcard and
// `_` as the single-character wildcard:
// ```v
// pattern := '%cat%'
// input := 'dog_cat_dog'
// assert WildMatchPattern.new_with_wildcards(&pattern, `%`, `_`).matches(&input)
// ```
module wildmatch

import arrays
import std_char

// Translated from wildmatch 2.6.1 src/lib.rs at
// ca6568be7e9cf5b4487bae0ca5c8068bf27e6c38. The published crate checksum is
// 29333c3ea1ba8b17211763463ff24ee84e41c78224c16b001cd907e663a38c68.

// A wildcard matcher using `*` as the multi-character wildcard and `?` as
// the single-character wildcard.
pub type WildMatch = WildMatchPattern

// Wildcard matcher used to match strings.
//
// `multi_wildcard` is the character used to represent a
// multiple-character wildcard (e.g., `*`), and `single_wildcard` is the
// character used to represent a single-character wildcard (e.g., `?`).
//
// Panics if both wildcard characters are identical. Rust checks its char
// const generic arguments at compile time; V has no char const generics,
// so explicit wildcard constructors validate their immutable configuration.
//
// Examples:
// ```v
// empty := ''
// // Fails at construction: '*' cannot be both wildcards.
// WildMatchPattern.new_with_wildcards(&empty, `*`, `*`)
// ```
//
// ```v
// empty := ''
// // Fails at construction: '*' cannot be both wildcards.
// WildMatchPattern.new_case_insensitive_with_wildcards(&empty, `*`, `*`)
// ```
//
// ```v
// empty := ''
// // Compiles and constructs successfully.
// WildMatchPattern.new(&empty)
// ```
//
// ```v
// empty := ''
// // Compiles and constructs successfully.
// WildMatchPattern.new_case_insensitive(&empty)
// ```
// The source's optional serde feature is disabled in Codex's pinned workspace.
// Runtime equivalents of Debug, Clone, PartialEq, PartialOrd and Default are
// implemented in derive.v. Wildcard configuration replaces type parameters;
// it is not part of the source's pattern/debug fields.
pub struct WildMatchPattern {
	multi_wildcard  rune = `*`
	single_wildcard rune = `?`
mut:
	pattern_data     []rune
	case_insensitive bool
}

pub fn (m &WildMatchPattern) fmt[F](mut formatter F) ! {
	for ch in m.pattern_data {
		formatter.write_char(ch)!
	}
}

// V's Display entry point collects the same Unicode characters as fmt.
pub fn (m &WildMatchPattern) str() string {
	return m.pattern_data.string()
}

// Constructor with pattern which can be used for matching.
pub fn WildMatchPattern.new(pattern &string) WildMatchPattern {
	return WildMatchPattern.new_with_wildcards(pattern, `*`, `?`)
}

// The explicit rune arguments represent Rust's MULTI_WILDCARD and SINGLE_WILDCARD
// const generic parameters; the simplification below is the source constructor.
pub fn WildMatchPattern.new_with_wildcards(pattern &string, multi_wildcard rune, single_wildcard rune) WildMatchPattern {
	assert multi_wildcard != single_wildcard, 'single and multi wildcards cannot be the same'

	mut simplified := pattern.runes()
	mut new_len := simplified.len
	mut wildcard_count := 0

	for idx := simplified.len - 1; idx >= 0; idx-- {
		if simplified[idx] == multi_wildcard {
			wildcard_count++
		} else {
			if wildcard_count > 1 {
				new_len -= wildcard_count - 1
				arrays.rotate_left(mut simplified[idx + 1..], wildcard_count - 1)
			}
			wildcard_count = 0
		}
	}
	if wildcard_count > 1 {
		new_len -= wildcard_count - 1
		arrays.rotate_left(mut simplified, wildcard_count - 1)
	}

	simplified.trim(new_len)

	return WildMatchPattern{
		multi_wildcard:   multi_wildcard
		single_wildcard:  single_wildcard
		pattern_data:     simplified
		case_insensitive: false
	}
}

// Constructor with pattern which can be used for matching with case-insensitive comparison.
pub fn WildMatchPattern.new_case_insensitive(pattern &string) WildMatchPattern {
	mut m := WildMatchPattern.new(pattern)
	m.case_insensitive = true
	return m
}

pub fn WildMatchPattern.new_case_insensitive_with_wildcards(pattern &string, multi_wildcard rune, single_wildcard rune) WildMatchPattern {
	mut m := WildMatchPattern.new_with_wildcards(pattern, multi_wildcard, single_wildcard)
	m.case_insensitive = true
	return m
}

// Deprecated since wildmatch 2.0.0.
@[deprecated: 'use `matches` instead']
pub fn (m &WildMatchPattern) is_match(input &string) bool {
	return m.matches(input)
}

// Returns true if pattern applies to the given input string.
pub fn (m &WildMatchPattern) matches(input &string) bool {
	if m.pattern_data.len == 0 {
		return input.len == 0
	}
	// V stores the source's borrowed Chars iterator as a scalar array and a
	// cursor. Cloning that iterator copies only the cursor; it does not clone
	// input characters or change the source's backtracking transitions.
	input_chars := input.runes()
	mut input_idx := 0
	mut pattern_idx := 0
	if input_idx < input_chars.len {
		mut input_char := input_chars[input_idx]
		input_idx++
		// -1 is the out-of-range sentinel corresponding to Rust's usize::MAX.
		mut start_idx := -1
		mut matched := 0

		for {
			if pattern_idx < m.pattern_data.len && m.pattern_data[pattern_idx] == m.multi_wildcard {
				start_idx = pattern_idx
				matched = input_idx
				pattern_idx++
			} else if pattern_idx < m.pattern_data.len
				&& (m.pattern_data[pattern_idx] == m.single_wildcard
					|| m.pattern_data[pattern_idx] == input_char
					|| (m.case_insensitive
						&& std_char.to_lowercase(m.pattern_data[pattern_idx]) == std_char.to_lowercase(input_char))) {
				pattern_idx++
				if input_idx < input_chars.len {
					input_char = input_chars[input_idx]
					input_idx++
				} else {
					break
				}
			} else if start_idx != -1 {
				pattern_idx = start_idx + 1
				if matched < input_chars.len {
					input_char = input_chars[matched]
					matched++
				} else {
					break
				}
				input_idx = matched
			} else {
				return false
			}
		}
	}

	for pattern_idx < m.pattern_data.len && m.pattern_data[pattern_idx] == m.multi_wildcard {
		pattern_idx++
	}

	// If we have reached the end of both the pattern and the text, the pattern matches the text.
	return pattern_idx == m.pattern_data.len
}

// Returns the pattern string.
// N.B. Consecutive multi-wildcards are simplified to a single multi-wildcard.
pub fn (m &WildMatchPattern) pattern() string {
	return m.pattern_data.string()
}

// Returns the pattern string as a slice of chars.
pub fn (m &WildMatchPattern) pattern_chars() &[]rune {
	return &m.pattern_data
}

// Returns if the pattern is case-insensitive.
pub fn (m &WildMatchPattern) is_case_insensitive() bool {
	return m.case_insensitive
}

// Rust implements PartialEq<&str> separately from PartialEq<Self>. V cannot
// overload == for both right-hand types, so this spelling preserves that API.
pub fn (m &WildMatchPattern) equals_str(other &string) bool {
	return m.matches(other)
}

// V aliases require explicit forwarding for associated constructors.
pub fn WildMatch.new(pattern &string) WildMatch {
	return WildMatch(WildMatchPattern.new(pattern))
}

pub fn WildMatch.new_case_insensitive(pattern &string) WildMatch {
	return WildMatch(WildMatchPattern.new_case_insensitive(pattern))
}
