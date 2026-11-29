module shlex

fn shlex_owned_fixture(value string) string {
	$if ownership ? {
		return value.to_owned()
	} $else {
		return value.clone()
	}
}

fn test_quoting_borrows_reusable_strings_and_words() ! {
	plain := shlex_owned_fixture('plain')
	quoted := shlex_owned_fixture("'hello!world")
	quoter := Quoter.new()
	assert quoter.quote(&plain)! == 'plain'
	assert quoter.quote(&plain)! == 'plain'
	assert quoter.quote(&quoted)! == '"\'hello"\'!world\''
	assert quoter.quote(&quoted)! == '"\'hello"\'!world\''
	assert plain == 'plain'
	assert quoted == "'hello!world"
	words := [shlex_owned_fixture('one'), shlex_owned_fixture('two words')]
	assert quoter.join(&words)! == "one 'two words'"
	assert quoter.join(&words)! == "one 'two words'"
	assert words == ['one', 'two words']
}

fn test_allow_nul_and_u128_mask_mapping() ! {
	for c in 0 .. 128 {
		assert unquoted_ok_fast(u8(c)) == unquoted_ok(u8(c))
	}
	nul := shlex_owned_fixture('a\0b')
	quoter := Quoter.new().allow_nul(true)
	assert quoter.quote(&nul)! == "'a\0b'"
	assert quoter.clone().quote(&nul)! == "'a\0b'"
	assert nul == 'a\0b'
	if _ := Quoter.new().quote(&nul) {
		assert false, 'default settings must keep rejecting NUL'
	} else {
		assert err.msg() == 'cannot shell-quote string containing nul byte'
	}
}

struct QuoteDebugRecorder {
mut:
	events []string
	fail   bool
}

fn (mut formatter QuoteDebugRecorder) write_str(value &string) ! {
	if formatter.fail {
		return error('formatter failed')
	}
	formatter.events << value.clone()
}

fn (mut formatter QuoteDebugRecorder) debug_struct_field1_finish[T](name &string, field &string, value &T) ! {
	if formatter.fail {
		return error('formatter failed')
	}
	formatter.events << '${*name}.${*field}'
	$if T is bool {
		formatter.events << (*value).str()
	} $else {
		value.debug_fmt(mut formatter)!
	}
}

struct QuoteHashRecorder {
mut:
	writes int
}

fn (mut recorder QuoteHashRecorder) write(value &[]u8) {
	_ = value
	recorder.writes++
}

fn test_quote_error_traits_and_quoter_debug_keep_source_operations() ! {
	nul := shlex_owned_fixture('\0')
	if _ := try_quote(&nul) {
		assert false, 'expected QuoteError::Nul'
	} else {
		assert err is QuoteError
		quote_error := err as QuoteError
		cloned := quote_error.clone()
		assert cloned == quote_error
		assert quote_error.cmp(&cloned) == 0
		assert quote_error.partial_cmp(&cloned)? == 0
		assert !(quote_error < cloned)
		assert quote_error.source() == none
		mut hasher := QuoteHashRecorder{}
		quote_error.hash(mut hasher)
		assert hasher.writes == 0
		mut formatter := QuoteDebugRecorder{}
		quote_error.debug_fmt(mut formatter)!
		assert formatter.events == ['Nul']
		assert quote_error.str() == 'cannot shell-quote string containing nul byte'
		mut failing := QuoteDebugRecorder{ fail: true }
		if _ := quote_error.debug_fmt(mut failing) {
			assert false, 'formatter errors must propagate'
		} else {
			assert err.msg() == 'formatter failed'
		}
	}
	quoter := Quoter.new().allow_nul(true)
	mut formatter := QuoteDebugRecorder{}
	quoter.debug_fmt(mut formatter)!
	assert formatter.events == ['Quoter.inner', 'Quoter.allow_nul', 'true']
	mut failing := QuoteDebugRecorder{ fail: true }
	if _ := quoter.debug_fmt(mut failing) {
		assert false, 'formatter errors must propagate'
	} else {
		assert err.msg() == 'formatter failed'
	}
}

fn test_lexers_retain_heap_string_and_byte_owners() {
	input := shlex_owned_fixture("first 'two words'\\\n tail")
	bytes := input.bytes()
	for _ in 0 .. 3 {
		mut lexer := Shlex.new(&input)
		mut words := []string{}
		for {
			word := lexer.next() or { break }
			words << word
		}
		assert words == ['first', 'two words', 'tail']
		assert !lexer.had_error
		assert lexer.line_no == 2
		assert split(&input) or { panic('valid split') } == words

		mut byte_lexer := ByteShlex.new(&bytes)
		mut byte_words := [][]u8{}
		for {
			word := byte_lexer.next() or { break }
			byte_words << word
		}
		assert byte_words == ['first'.bytes(), 'two words'.bytes(), 'tail'.bytes()]
		assert !byte_lexer.had_error
		assert byte_lexer.line_no == 2
		assert split_bytes(&bytes) or { panic('valid byte split') } == byte_words
	}
	assert input == "first 'two words'\\\n tail"
	assert bytes == "first 'two words'\\\n tail".bytes()
}

fn test_lexer_error_state_discards_only_the_unfinished_token() {
	input := shlex_owned_fixture('kept "unfinished\n')
	mut lexer := Shlex.new(&input)
	assert lexer.next() or { panic('first token') } == 'kept'
	assert !lexer.had_error
	// DerefMut in the source exposes the byte iterator's public fields.
	lexer.line_no = 41
	if _ := lexer.next() {
		assert false, 'an unfinished token must be discarded'
	}
	assert lexer.had_error
	assert lexer.line_no == 42
	if _ := lexer.next() {
		assert false, 'the erroneous iterator is exhausted'
	}
	assert lexer.had_error
	assert lexer.line_no == 42
	lexer.had_error = false
	assert !lexer.had_error

	bytes := input.bytes()
	mut byte_lexer := ByteShlex.new(&bytes)
	assert byte_lexer.next() or { panic('first byte token') } == 'kept'.bytes()
	if _ := byte_lexer.next() {
		assert false, 'an unfinished byte token must be discarded'
	}
	assert byte_lexer.had_error
	assert byte_lexer.line_no == 2
	if _ := split(&input) {
		assert false, 'split discards all words when its lexer had an error'
	}
	if _ := split_bytes(&bytes) {
		assert false, 'byte split discards all words when its lexer had an error'
	}
	assert input == 'kept "unfinished\n'
}

fn test_lexer_double_quotes_keep_source_escape_branches() {
	input := shlex_owned_fixture('"\\\$ \\` \\" \\\\ \\x\\\n"')
	assert split(&input) or { panic('double quote escapes') } == ['\$ ` " \\ \\x']
	bytes := input.bytes()
	assert split_bytes(&bytes) or { panic('double quote byte escapes') } == ['\$ ` " \\ \\x'.bytes()]
	assert input == '"\\\$ \\` \\" \\\\ \\x\\\n"'
}

fn test_lexer_empty_words_nul_comments_and_newline_continuation() {
	input := shlex_owned_fixture(' \n#comment\n\'\' "" \r\0x \\\n')
	mut lexer := Shlex.new(&input)
	mut words := []string{}
	for {
		word := lexer.next() or { break }
		words << word
	}
	assert words == ['', '', '\r\0x', '']
	assert lexer.line_no == 4
	assert !lexer.had_error
	assert input == ' \n#comment\n\'\' "" \r\0x \\\n'
	empty := shlex_owned_fixture('')
	assert split(&empty) or { panic('empty input is valid') } == []string{}
}
