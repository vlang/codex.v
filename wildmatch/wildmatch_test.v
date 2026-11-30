module wildmatch

import rand

// Original wildmatch 2.6.1 src/lib.rs tests, including all 93 parameterized cases.

struct MatchCase {
	pattern string
	input   string
}

fn test_is_match_random() {
	pattern_len := 100
	alphanumeric := 'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789'
	for _ in 0 .. 1_000 {
		mut pattern := rand.string_from_set(alphanumeric, pattern_len)
		for _ in 0 .. (rand.intn(15) or { panic(err) }) {
			idx := rand.intn(pattern_len) or { panic(err) }
			pattern = pattern[..idx] + '?' + pattern[idx + 1..]
		}
		for _ in 0 .. (rand.intn(15) or { panic(err) }) {
			idx := rand.intn(pattern_len) or { panic(err) }
			pattern = pattern[..idx] + '*' + pattern[idx + 1..]
		}
		m := WildMatch.new(&pattern)
		for pattern_idx in 0 .. (rand.intn(1_000) or { panic(err) }) {
			mut input := pattern.clone()
			for idx := pattern.len - 1; idx >= 0; idx-- {
				ch := pattern[idx]
				if ch == `?` {
					rand_char := rand.string_from_set(alphanumeric, 1)
					input = input[..idx] + rand_char + input[idx + 1..]
				}
				if ch == `*` {
					rand_char := rand.string_from_set(alphanumeric, rand.intn(15) or { panic(err) })
					input = input[..idx] + rand_char + input[idx + 1..]
				}
			}
			assert m.matches(&input), "Pattern (${pattern_idx}): ${pattern} doesn't match input: ${input}"
		}
	}
}

fn test_is_match() {
	input := 'cat'
	for pattern in [
		'**',
		'*',
		'*?*',
		'c*',
		'c?*',
		'???',
		'c?t',
		'cat',
		'*cat',
		'cat*',
	] {
		m := WildMatch.new(&pattern)
		assert m.matches(&input)
	}
}

fn test_is_match_case_insensitive() {
	cases := [
		MatchCase{ pattern: 'CAT', input: 'cat' },
		MatchCase{ pattern: 'CAT', input: 'CAT' },
		MatchCase{ pattern: 'CA?', input: 'Cat' },
		MatchCase{ pattern: 'C*', input: 'cAt' },
		MatchCase{ pattern: 'C?*', input: 'cAT' },
		MatchCase{ pattern: 'C**', input: 'caT' },
		MatchCase{ pattern: 'КОТ', input: 'кот' },
		MatchCase{ pattern: 'КОТ', input: 'КОТ' },
		MatchCase{ pattern: 'КО?', input: 'Кот' },
		MatchCase{ pattern: 'К*', input: 'кОт' },
		MatchCase{ pattern: 'К?*', input: 'кОТ' },
		MatchCase{ pattern: 'К**', input: 'коТ' },
	]
	for entry in cases {
		m := WildMatch.new_case_insensitive(&entry.pattern)
		assert m.matches(&entry.input)
	}
}

fn test_no_match() {
	input := 'cat'
	for pattern in [
		'*d*',
		'*d',
		'd*',
		'*c',
		'?',
		'??',
		'????',
		'?????',
		'*????',
		'cats',
		'cat?',
		'cacat',
		'cat*dog',
		'CAT',
	] {
		m := WildMatch.new(&pattern)
		assert !m.matches(&input)
	}
}

fn test_no_match_long() {
	cases := [
		MatchCase{ pattern: '1', input: '' },
		MatchCase{ pattern: '?', input: '' },
		MatchCase{ pattern: '?', input: '11' },
		MatchCase{ pattern: '*1?', input: '123' },
		MatchCase{ pattern: '*12', input: '122' },
		MatchCase{ pattern: 'cat?', input: 'wildcats' },
		MatchCase{ pattern: 'cat*', input: 'wildcats' },
		MatchCase{ pattern: '*x*', input: 'wildcats' },
		MatchCase{ pattern: '*a', input: 'wildcats' },
		MatchCase{ pattern: '', input: 'wildcats' },
		MatchCase{ pattern: ' ', input: 'wildcats' },
		MatchCase{ pattern: ' ', input: '\n' },
		MatchCase{ pattern: ' ', input: '\t' },
		MatchCase{ pattern: '???', input: 'wildcats' },
	]
	for entry in cases {
		m := WildMatch.new(&entry.pattern)
		assert !m.matches(&entry.input)
	}
}

fn test_match_long() {
	cases := [
		MatchCase{ pattern: '*', input: '' },
		MatchCase{ pattern: '*', input: '1' },
		MatchCase{ pattern: '?', input: '1' },
		MatchCase{ pattern: '*121', input: '12121' },
		MatchCase{ pattern: '?*3', input: '111333' },
		MatchCase{ pattern: '*113', input: '1113' },
		MatchCase{ pattern: '*113', input: '113' },
		MatchCase{ pattern: '*113', input: '11113' },
		MatchCase{ pattern: '*113', input: '111113' },
		MatchCase{ pattern: '*???a', input: 'bbbba' },
		MatchCase{ pattern: '*???a', input: 'bbbbba' },
		MatchCase{ pattern: '*???a', input: 'bbbbbba' },
		MatchCase{ pattern: '*o?a*', input: 'foobar' },
		MatchCase{ pattern: '*ooo?ar', input: 'foooobar' },
		MatchCase{ pattern: '*o?a*r', input: 'foobar' },
		MatchCase{ pattern: '*cat*', input: 'd&(*og_cat_dog' },
		MatchCase{ pattern: '*?*', input: 'd&(*og_cat_dog' },
		MatchCase{ pattern: '*a*', input: 'd&(*og_cat_dog' },
		MatchCase{ pattern: 'a*b', input: 'a*xb' },
		MatchCase{ pattern: '*', input: '*' },
		MatchCase{ pattern: '*', input: '?' },
		MatchCase{ pattern: '?', input: '?' },
		MatchCase{ pattern: 'wildcats', input: 'wildcats' },
		MatchCase{ pattern: 'wild*cats', input: 'wild?cats' },
		MatchCase{ pattern: 'wi*ca*s', input: 'wildcats' },
		MatchCase{ pattern: 'wi*ca?s', input: 'wildcats' },
		MatchCase{ pattern: '*o?', input: 'hog_cat_dog' },
		MatchCase{ pattern: '*o?', input: 'cat_dog' },
		MatchCase{ pattern: '*at_dog', input: 'cat_dog' },
		MatchCase{ pattern: ' ', input: ' ' },
		MatchCase{ pattern: '* ', input: '\n ' },
		MatchCase{ pattern: '\n', input: '\n' },
		MatchCase{ pattern: '*32', input: '432' },
		MatchCase{ pattern: '*32', input: '332' },
		MatchCase{ pattern: '*332', input: '332' },
		MatchCase{ pattern: '*32', input: '32' },
		MatchCase{ pattern: '*32', input: '3232' },
		MatchCase{ pattern: '*32', input: '3232332' },
		MatchCase{ pattern: '*?2', input: '332' },
		MatchCase{ pattern: '*?2', input: '3332' },
		MatchCase{ pattern: '33*', input: '333' },
		MatchCase{ pattern: 'da*da*da*', input: 'daaadabadmanda' },
		MatchCase{ pattern: '*?', input: 'xx' },
	]
	for entry in cases {
		m := WildMatch.new(&entry.pattern)
		assert m.matches(&entry.input), 'Expected pattern ${entry.pattern} to match ${entry.input}'
	}
}

fn test_complex_pattern() {
	text := 'Lorem ipsum dolor sit amet, ' +
		'consetetur sadipscing elitr, sed diam nonumy eirmod tempor ' +
		'invidunt ut labore et dolore magna aliquyam erat, sed diam ' +
		'voluptua. At vero eos et accusam et justo duo dolores et ea ' +
		'rebum. Stet clita kasd gubergren, no sea takimata sanctus est ' +
		'Lorem ipsum dolor sit amet.'
	complex_pattern := 'Lorem?ipsum*dolore*ea* ?????ata*.'
	m := WildMatch.new(&complex_pattern)
	assert m.matches(&text)
}

fn test_complex_pattern_alternative_wildcards() {
	text := 'Lorem ipsum dolor sit amet, ' +
		'consetetur sadipscing elitr, sed diam nonumy eirmod tempor ' +
		'invidunt ut labore et dolore magna aliquyam erat, sed diam ' +
		'voluptua. At vero eos et accusam et justo duo dolores et ea ' +
		'rebum. Stet clita kasd gubergren, no sea takimata sanctus est ' +
		'Lorem ipsum dolor sit amet.'
	complex_pattern := 'Lorem_ipsum%dolore%ea% _____ata%.'
	m := WildMatchPattern.new_with_wildcards(&complex_pattern, `%`, `_`)
	assert m.matches(&text)
}

fn test_compare_via_equal() {
	pattern := 'c?*'
	cat := 'cat'
	car := 'car'
	dog := 'dog'
	m := WildMatch.new(&pattern)
	assert m.equals_str(&cat)
	assert m.equals_str(&car)
	assert !m.equals_str(&dog)
}

fn test_compare_empty() {
	empty := ''
	bar := 'bar'
	m := WildMatch.new(&empty)
	assert !m.equals_str(&bar)
	assert m.equals_str(&empty)
}

fn test_compare_default() {
	empty := ''
	bar := 'bar'
	m := WildMatch.default()
	assert m.equals_str(&empty)
	assert !m.equals_str(&bar)
}

fn test_compare_wild_match() {
	empty := ''
	abc := 'abc'
	a_bc := 'a*bc'
	a_single_bc := 'a?bc'
	a_multis_c := 'a***c'
	a_c := 'a*c'
	assert WildMatch.default() == WildMatch.new(&empty)
	assert WildMatch.new(&abc) == WildMatch.new(&abc)
	assert WildMatch.new(&a_bc) == WildMatch.new(&a_bc)
	assert WildMatch.new(&abc) != WildMatch.new(&a_bc)
	assert WildMatch.new(&a_bc) != WildMatch.new(&a_single_bc)
	assert WildMatch.new(&a_multis_c) == WildMatch.new(&a_c)
}

fn test_print_string() {
	pattern := 'Foo/Bar'
	m := WildMatch.new(&pattern)
	assert m.str() == 'Foo/Bar'
}

fn test_to_string_f() {
	pattern := 'F'
	m := WildMatch.new(&pattern)
	assert m.str() == 'F'
}

fn test_to_string_with_star() {
	a_bc := 'a*bc'
	a_multi_bc := 'a**bc'
	a_bc_ := 'a*bc*'
	assert WildMatch.new(&a_bc).str() == 'a*bc'
	assert WildMatch.new(&a_multi_bc).str() == 'a*bc'
	assert WildMatch.new(&a_bc_).str() == 'a*bc*'
}

fn test_to_string_with_question_sign() {
	a_single_bc := 'a?bc'
	a_singles_bc := 'a??bc'
	assert WildMatch.new(&a_single_bc).str() == 'a?bc'
	assert WildMatch.new(&a_singles_bc).str() == 'a??bc'
}

fn test_to_string_empty() {
	pattern := ''
	m := WildMatch.new(&pattern)
	assert m.str() == ''
}
