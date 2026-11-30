module wildmatch

struct OwnershipMatchCase {
	pattern string
	input   string
}

fn owned_text(value &string) string {
	$if ownership ? {
		return value.to_owned()
	}
	return value.clone()
}

fn test_borrowed_pattern_and_input_remain_reusable() {
	pattern_literal := '**КО?*'
	input_literal := 'кот'
	pattern := owned_text(&pattern_literal)
	input := owned_text(&input_literal)
	m := WildMatchPattern.new_case_insensitive(&pattern)
	for _ in 0 .. 3 {
		assert m.matches(&input)
		assert m.equals_str(&input)
		assert m.is_case_insensitive()
		assert m.pattern() == '*КО?*'
		assert m.str() == '*КО?*'
		chars := m.pattern_chars()
		assert *chars == [`*`, `К`, `О`, `?`, `*`]
		assert pattern == pattern_literal
		assert input == input_literal
	}
	mut copied := m.clone()
	assert copied.equals(&m)
	assert voidptr(copied.pattern_data.data) != voidptr(m.pattern_data.data)
	copied.pattern_data[1] = `Д`
	assert !copied.equals(&m)
	assert m.pattern() == '*КО?*'
	assert m.matches(&input)
	assert pattern == pattern_literal
	assert input == input_literal
}

fn test_source_character_lowercase_keeps_scalar_boundaries() {
	cases := [
		OwnershipMatchCase{ pattern: 'İ', input: 'i' },
		OwnershipMatchCase{ pattern: 'İ', input: 'i\u0307' },
		OwnershipMatchCase{ pattern: 'Σ', input: 'ς' },
		OwnershipMatchCase{ pattern: 'ß', input: 'ss' },
	]
	for entry in cases {
		m := WildMatchPattern.new_case_insensitive(&entry.pattern)
		assert !m.matches(&entry.input)
	}
	for entry in [
		OwnershipMatchCase{ pattern: 'İ', input: 'İ' },
		OwnershipMatchCase{ pattern: 'Σ', input: 'σ' },
		OwnershipMatchCase{ pattern: 'ΟΣ', input: 'οσ' },
		OwnershipMatchCase{ pattern: 'ẞ', input: 'ß' },
		OwnershipMatchCase{ pattern: '\uA7CB', input: '\u0264' },
		OwnershipMatchCase{ pattern: '\U00010D50', input: '\U00010D70' },
	] {
		m := WildMatchPattern.new_case_insensitive(&entry.pattern)
		assert m.matches(&entry.input)
	}
}

fn test_configurable_unicode_wildcards_and_simplification() {
	pattern := '猫猫A犬猫猫b猫猫'
	m := WildMatchPattern.new_case_insensitive_with_wildcards(&pattern, `猫`, `犬`)
	input := 'prefixa🦀tailBend'
	assert m.matches(&input)
	assert m.pattern() == '猫A犬猫b猫'
	assert m.pattern_chars().len == 6
	assert m.is_case_insensitive()
	assert m.clone() == m
	for entry in [
		OwnershipMatchCase{ pattern: '*****', input: '*' },
		OwnershipMatchCase{ pattern: '***a****b*****', input: '*a*b*' },
		OwnershipMatchCase{ pattern: 'a****b***c', input: 'a*b*c' },
		OwnershipMatchCase{ pattern: '??***??', input: '??*??' },
	] {
		assert WildMatchPattern.new(&entry.pattern).pattern() == entry.input
	}
}

fn test_derived_order_and_default_preserve_source_field_order() {
	a := 'a'
	ab := 'ab'
	b := 'b'
	plain := WildMatchPattern.new(&a)
	insensitive := WildMatchPattern.new_case_insensitive(&a)
	prefix := WildMatchPattern.new(&ab)
	later := WildMatchPattern.new(&b)
	assert plain.partial_cmp(&plain) or { panic('same configuration') } == 0
	assert plain.partial_cmp(&insensitive) or { panic('same configuration') } == -1
	assert insensitive.partial_cmp(&plain) or { panic('same configuration') } == 1
	assert insensitive.partial_cmp(&prefix) or { panic('same configuration') } == -1
	assert prefix.partial_cmp(&later) or { panic('same configuration') } == -1
	assert later.partial_cmp(&prefix) or { panic('same configuration') } == 1
	assert !plain.equals(&insensitive)
	assert plain < insensitive
	assert plain <= plain
	assert insensitive > plain
	assert insensitive >= plain
	other_configuration := WildMatchPattern.new_with_wildcards(&a, `%`, `_`)
	assert !plain.equals(&other_configuration)
	assert plain.partial_cmp(&other_configuration) == none
	empty := ''
	default_pattern := WildMatchPattern.default_with_wildcards(`%`, `_`)
	assert default_pattern.equals_str(&empty)
	assert default_pattern == WildMatchPattern.new_with_wildcards(&empty, `%`, `_`)
	assert !default_pattern.is_case_insensitive()
	// Rust derives Default without evaluating the constructor's const assertion.
	same_character_default := WildMatchPattern.default_with_wildcards(`*`, `*`)
	assert same_character_default.pattern() == ''
	assert same_character_default.equals_str(&empty)
}

struct DisplayTrace {
mut:
	chars   []rune
	fail_at int = -1
}

fn (mut trace DisplayTrace) write_char(value rune) ! {
	if trace.chars.len == trace.fail_at {
		return error('caller formatter failure')
	}
	trace.chars << value
}

struct DebugTrace {
mut:
	events           []string
	pattern          []rune
	case_insensitive bool
	fail             bool
}

struct StructTrace {
mut:
	trace &DebugTrace
}

fn (mut trace DebugTrace) debug_struct(name &string) StructTrace {
	trace.events << name.clone()
	return StructTrace{ trace: &trace }
}

fn (mut builder StructTrace) field[T](name &string, value &T) {
	builder.trace.events << name.clone()
	$if T is []rune {
		builder.trace.pattern = value.clone()
	} $else $if T is bool {
		builder.trace.case_insensitive = *value
	}
}

fn (mut builder StructTrace) finish() ! {
	if builder.trace.fail {
		return error('caller formatter failure')
	}
	builder.trace.events << 'finish'
}

fn test_display_and_debug_borrow_fields_and_propagate_writer_errors() ! {
	literal := 'İ**?'
	pattern := owned_text(&literal)
	m := WildMatchPattern.new_case_insensitive(&pattern)
	mut display := DisplayTrace{}
	m.fmt(mut display)!
	assert display.chars == [`İ`, `*`, `?`]
	mut failed_display := DisplayTrace{ fail_at: 1 }
	if _ := m.fmt(mut failed_display) {
		assert false, 'expected caller formatter failure'
	} else {
		assert err.msg() == 'caller formatter failure'
	}
	assert failed_display.chars == [`İ`]
	mut debug := DebugTrace{}
	m.debug_fmt(mut debug)!
	m.debug_fmt(mut debug)!
	assert debug.events == ['WildMatchPattern', 'pattern', 'case_insensitive', 'finish',
		'WildMatchPattern', 'pattern', 'case_insensitive', 'finish']
	assert debug.pattern == [`İ`, `*`, `?`]
	assert debug.case_insensitive
	mut failed_debug := DebugTrace{ fail: true }
	if _ := m.debug_fmt(mut failed_debug) {
		assert false, 'expected caller formatter failure'
	} else {
		assert err.msg() == 'caller formatter failure'
	}
	assert pattern == literal
	assert m.pattern() == 'İ*?'
}

fn test_source_documentation_examples() {
	for entry in [
		OwnershipMatchCase{ pattern: 'cat', input: 'cat' },
		OwnershipMatchCase{ pattern: '*cat*', input: 'dog_cat_dog' },
		OwnershipMatchCase{ pattern: 'c?t', input: 'cat' },
		OwnershipMatchCase{ pattern: 'c?t', input: 'cot' },
	] {
		assert WildMatch.new(&entry.pattern).matches(&entry.input)
	}
	cat := 'cat'
	for pattern in ['dog', '*d', '????', '?'] {
		assert !WildMatch.new(&pattern).matches(&cat)
	}
	pattern := '%cat%'
	input := 'dog_cat_dog'
	assert WildMatchPattern.new_with_wildcards(&pattern, `%`, `_`).matches(&input)
	empty := ''
	assert WildMatchPattern.new(&empty).matches(&empty)
	assert WildMatchPattern.new_case_insensitive(&empty).matches(&empty)
}
