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
