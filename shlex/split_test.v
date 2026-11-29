module shlex

import encoding.utf8

struct SplitTestItem {
	input  string
	output ?[]string
}

// The twenty source vectors are identical in lib.rs and bytes.rs. The latter
// adds INVALID_UTF8, exercised separately below. Each expected Option is kept.
fn split_test_items() []SplitTestItem {
	return [
		SplitTestItem{ input: 'foo\$baz', output: ['foo\$baz'] },
		SplitTestItem{ input: 'foo baz', output: ['foo', 'baz'] },
		SplitTestItem{ input: 'foo"bar"baz', output: ['foobarbaz'] },
		SplitTestItem{ input: 'foo "bar"baz', output: ['foo', 'barbaz'] },
		SplitTestItem{ input: '   foo \nbar', output: ['foo', 'bar'] },
		SplitTestItem{ input: 'foo\\\nbar', output: ['foobar'] },
		SplitTestItem{ input: '"foo\\\nbar"', output: ['foobar'] },
		SplitTestItem{ input: "'baz\\\$b'", output: ['baz\\\$b'] },
		SplitTestItem{ input: "'baz\\''", output: none },
		SplitTestItem{ input: '\\', output: none },
		SplitTestItem{ input: '"\\', output: none },
		SplitTestItem{ input: "'\\", output: none },
		SplitTestItem{ input: '"', output: none },
		SplitTestItem{ input: "'", output: none },
		SplitTestItem{ input: 'foo #bar\nbaz', output: ['foo', 'baz'] },
		SplitTestItem{ input: 'foo #bar', output: ['foo'] },
		SplitTestItem{ input: 'foo#bar', output: ['foo#bar'] },
		SplitTestItem{ input: 'foo"#bar', output: none },
		SplitTestItem{ input: "'\\n'", output: ['\\n'] },
		SplitTestItem{ input: "'\\\\n'", output: ['\\\\n'] },
	]
}

fn test_split() {
	cases := split_test_items()
	for index in 0 .. cases.len {
		item := &cases[index]
		if output := item.output {
			actual := split(&item.input) or { panic('valid source split failed') }
			assert actual == output
		} else {
			if _ := split(&item.input) {
				assert false, 'erroneous source input produced words'
			}
		}
	}
}

fn test_lineno() {
	input := '\nfoo\nbar'
	mut sh := Shlex.new(&input)
	for {
		word := sh.next() or { break }
		if word == 'bar' {
			assert sh.line_no == 3
		}
	}
}

fn test_invalid_utf8() {
	invalid_utf8 := [u8(0xa1)].bytestr()
	// Check that our test string is actually invalid UTF-8.
	assert !utf8.validate_str(invalid_utf8)
}

fn test_split_bytes() {
	cases := split_test_items()
	for index in 0 .. cases.len {
		item := &cases[index]
		input := item.input.bytes()
		if output := item.output {
			mut expected := [][]u8{}
			for word_index in 0 .. output.len {
				expected << output[word_index].bytes()
			}
			actual := split_bytes(&input) or { panic('valid source byte split failed') }
			assert actual == expected
		} else {
			if _ := split_bytes(&input) {
				assert false, 'erroneous source byte input produced words'
			}
		}
	}
	invalid_utf8 := [u8(0xa1)]
	assert split_bytes(&invalid_utf8) or { panic('byte split rejected non-UTF8 input') } == [[u8(0xa1)]]
}

fn test_lineno_bytes() {
	input := '\nfoo\nbar'.bytes()
	mut sh := ByteShlex.new(&input)
	for {
		word := sh.next() or { break }
		if word == 'bar'.bytes() {
			assert sh.line_no == 3
		}
	}
}
