module shlex

// Original shlex 1.3.0 quoting tests from src/lib.rs.
fn test_quote() ! {
	// A list of (unquoted, quoted) pairs in an ad-hoc format: "NL" means a
	// literal newline, and no other escapes apply. This avoids putting shell
	// test strings through source-language escaping on top of tested escaping.
	tests := $embed_file('testdata/quote_cases.txt').to_string()
	mut ok := true
	for test_case in tests.trim_space().split('\n') {
		mut collected := []string{}
		for part in test_case.replace('NL', '\n').split('=>') {
			collected << part.trim_space().trim_left('<').trim_right('>').clone()
		}
		parts := collected
		assert parts.len == 2
		unquoted := &parts[0]
		quoted_expected := &parts[1]
		quoted_actual := try_quote(unquoted)!
		if *quoted_expected != quoted_actual {
			println('FAIL: for input <${*unquoted}>, expected <${*quoted_expected}>, got <${quoted_actual}>')
			ok = false
		}
	}
	assert ok
}

fn test_join() {
	empty := []string{}
	assert join(&empty) == ''
	empty_word := ['']
	assert join(&empty_word) == "''"
	words := ['a', 'b']
	assert join(&words) == 'a b'
	spaced := ['foo bar', 'baz']
	assert join(&spaced) == "'foo bar' baz"
}

fn test_fallible() {
	nul_words := ['\0']
	if _ := try_join(&nul_words) {
		assert false, 'expected QuoteError::Nul'
	} else {
		assert err is QuoteError
		assert err as QuoteError == QuoteError{ kind: .nul }
	}
	nul := '\0'
	if _ := try_quote(&nul) {
		assert false, 'expected QuoteError::Nul'
	} else {
		assert err is QuoteError
		assert err as QuoteError == QuoteError{ kind: .nul }
	}
}

// Original shlex 1.3.0 quoting tests from src/bytes.rs. V strings retain bytes
// exactly, including invalid UTF-8, so the same quoter covers this byte API.
fn test_quote_bytes() {
	// Validate behavior with invalid UTF-8:
	invalid_utf8 := '\xa1'
	assert quote(&invalid_utf8) == "'\xa1'"
	// Replicate a few tests from lib.rs. No need to replicate all of them.
	empty := ''
	assert quote(&empty) == "''"
	plain := 'foobar'
	assert quote(&plain) == 'foobar'
	spaced := 'foo bar'
	assert quote(&spaced) == "'foo bar'"
	quotes := '\'"'
	assert quote(&quotes) == '"\'\\""'
	assert quote(&empty) == "''"
}

fn test_join_bytes() {
	// Validate behavior with invalid UTF-8:
	invalid_utf8 := ['\xa1']
	assert join(&invalid_utf8) == "'\xa1'"
	// Replicate a few tests from lib.rs. No need to replicate all of them.
	empty := []string{}
	assert join(&empty) == ''
	empty_word := ['']
	assert join(&empty_word) == "''"
}
