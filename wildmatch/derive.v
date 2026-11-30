module wildmatch

// Runtime equivalents of wildmatch 2.6.1's derived implementations.
pub fn WildMatchPattern.default() WildMatchPattern {
	return WildMatchPattern{}
}

// Derived Default does not evaluate the constructor's WILDCARDS_DIFFER assertion.
pub fn WildMatchPattern.default_with_wildcards(multi_wildcard rune, single_wildcard rune) WildMatchPattern {
	return WildMatchPattern{
		multi_wildcard:  multi_wildcard
		single_wildcard: single_wildcard
	}
}

pub fn WildMatch.default() WildMatch {
	return WildMatch(WildMatchPattern.default())
}

pub fn (m &WildMatchPattern) clone() WildMatchPattern {
	return WildMatchPattern{
		multi_wildcard:   m.multi_wildcard
		single_wildcard:  m.single_wildcard
		pattern_data:     m.pattern_data.clone()
		case_insensitive: m.case_insensitive
	}
}

pub fn (m &WildMatchPattern) equals(other &WildMatchPattern) bool {
	// Different wildcard configurations are distinct Rust instantiations.
	return m.multi_wildcard == other.multi_wildcard
		&& m.single_wildcard == other.single_wildcard
		&& m.pattern_data == other.pattern_data && m.case_insensitive == other.case_insensitive
}

pub fn (m &WildMatchPattern) == (other &WildMatchPattern) bool {
	return m.equals(other)
}

// The source's derived PartialOrd compares pattern first, then case_insensitive.
// -1, 0 and 1 represent Less, Equal and Greater. None represents different
// wildcard configurations, which Rust's type system does not let callers compare.
pub fn (m &WildMatchPattern) partial_cmp(other &WildMatchPattern) ?int {
	if m.multi_wildcard != other.multi_wildcard || m.single_wildcard != other.single_wildcard {
		return none
	}
	for idx in 0 .. if m.pattern_data.len < other.pattern_data.len {
		m.pattern_data.len
	} else {
		other.pattern_data.len
	} {
		if m.pattern_data[idx] < other.pattern_data[idx] {
			return -1
		}
		if m.pattern_data[idx] > other.pattern_data[idx] {
			return 1
		}
	}
	if m.pattern_data.len < other.pattern_data.len {
		return -1
	}
	if m.pattern_data.len > other.pattern_data.len {
		return 1
	}
	if m.case_insensitive == other.case_insensitive {
		return 0
	}
	return if m.case_insensitive { 1 } else { -1 }
}

// PartialOrd's less-than operator is true only for Some(Less).
pub fn (m &WildMatchPattern) < (other &WildMatchPattern) bool {
	order := m.partial_cmp(other) or { return false }
	return order < 0
}

pub fn (m &WildMatchPattern) debug_fmt[F](mut formatter F) ! {
	name := 'WildMatchPattern'
	pattern_field := 'pattern'
	case_field := 'case_insensitive'
	mut builder := formatter.debug_struct(&name)
	builder.field(&pattern_field, &m.pattern_data)
	builder.field(&case_field, &m.case_insensitive)
	builder.finish()!
}
