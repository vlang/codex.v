// Copyright 2015 Nicholas Allegra (comex).
// Licensed under the Apache License, Version 2.0 <https://www.apache.org/licenses/LICENSE-2.0> or
// the MIT license <https://opensource.org/licenses/MIT>, at your option. This file may not be
// copied, modified, or distributed except according to those terms.

module shlex

// Direct translation of the lexer in shlex 1.3.0, src/bytes.rs and src/lib.rs,
// commit 4a0724b0b62ef715467875b040a890ce75a8a829.

// An iterator that takes an input byte string and splits it into the words using
// the same syntax as the POSIX shell.
// V strings expose their bytes without allocating. The type parameter permits
// borrowing either that string owner or a native []u8 owner, preserving Rust's
// &[u8] borrow in both APIs. The position represents slice::Iter's advancing view.
pub struct ByteShlex[T] {
	in_bytes &T
mut:
	position int
pub mut:
	// The number of newlines read so far, plus one.
	line_no usize
	// An input string is erroneous if it ends while inside a quotation or right
	// after an unescaped backslash. Since Iterator has no mechanism to return an
	// error, Shlex discards the last token, ends the iteration, and sets had_error
	// to true; check it after finishing iteration.
	had_error bool
}

pub fn ByteShlex.new[T](in_bytes &T) ByteShlex[T] {
	$if T !is string && T !is []u8 {
		$compile_error('ByteShlex input must be a borrowed string or byte array')
	}
	return ByteShlex[T]{ in_bytes: in_bytes, line_no: 1, had_error: false }
}

fn (mut lexer ByteShlex[T]) parse_word(first u8) ?[]u8 {
	mut ch := first
	mut result := []u8{}
	for {
		match ch {
			`"` {
				lexer.parse_double(mut result) or {
					lexer.had_error = true
					return none
				}
			}
			`'` {
				lexer.parse_single(mut result) or {
					lexer.had_error = true
					return none
				}
			}
			`\\` {
				if ch2 := lexer.next_char() {
					if ch2 != `\n` { result << ch2 }
				} else {
					lexer.had_error = true
					return none
				}
			}
			` `, `\t`, `\n` { break }
			else { result << ch }
		}
		if ch2 := lexer.next_char() {
			ch = ch2
		} else {
			break
		}
	}
	return result
}

// The private source Result<(), ()> has only success/failure; V's optional void
// preserves those states without inventing an error message or payload.
fn (mut lexer ByteShlex[T]) parse_double(mut result []u8) ? {
	for {
		if ch2 := lexer.next_char() {
			match ch2 {
				`\\` {
					if ch3 := lexer.next_char() {
						match ch3 {
							// \$ => $
							`$`, `\x60`, `"`, `\\` { result << ch3 }
							// \<newline> => nothing
							`\n` {}
							// \x => =x
							else {
								result << `\\`
								result << ch3
							}
						}
					} else {
						return none
					}
				}
				`"` { return }
				else { result << ch2 }
			}
		} else {
			return none
		}
	}
}

fn (mut lexer ByteShlex[T]) parse_single(mut result []u8) ? {
	for {
		if ch2 := lexer.next_char() {
			match ch2 {
				`'` { return }
				else { result << ch2 }
			}
		} else {
			return none
		}
	}
}

fn (mut lexer ByteShlex[T]) next_char() ?u8 {
	if lexer.position == lexer.in_bytes.len { return none }
	res := (*lexer.in_bytes)[lexer.position]
	lexer.position++
	if res == `\n` { lexer.line_no++ }
	return res
}

pub fn (mut lexer ByteShlex[T]) next() ?[]u8 {
	if first := lexer.next_char() {
		mut ch := first
		// Skip initial whitespace.
		for {
			match ch {
				` `, `\t`, `\n` {}
				`#` {
					for {
						ch2 := lexer.next_char() or { break }
						if ch2 == `\n` { break }
					}
				}
				else { break }
			}
			if ch2 := lexer.next_char() {
				ch = ch2
			} else {
				return none
			}
		}
		return lexer.parse_word(ch)
	} else {
		// No initial character.
		return none
	}
}

// Convenience function that consumes the whole byte string at once. Returns
// None if the input was erroneous. This is shlex::bytes::split.
pub fn split_bytes(in_bytes &[]u8) ?[][]u8 {
	mut shl := ByteShlex.new(in_bytes)
	mut res := [][]u8{}
	for {
		word := shl.next() or { break }
		res << word
	}
	if shl.had_error { return none }
	return res
}

// An iterator that takes an input string and splits it into the words using
// the same syntax as the POSIX shell. See ByteShlex.
// Embedding maps the source's Deref and DerefMut to its byte iterator, including
// public line_no/had_error access; the wrapper supplies its String-valued next.
pub struct Shlex {
	ByteShlex[string]
}

pub fn Shlex.new(in_str &string) Shlex {
	return Shlex{ ByteShlex: ByteShlex.new(in_str) }
}

pub fn (mut lexer Shlex) next() ?string {
	byte_word := lexer.ByteShlex.next() or { return none }
	// Safety: given valid UTF-8, ByteShlex always returns valid UTF-8. V's bytestr
	// constructs an owned string where Rust transfers the Vec allocation.
	return byte_word.bytestr()
}

// Convenience function that consumes the whole string at once. Returns None
// if the input was erroneous.
pub fn split(in_str &string) ?[]string {
	mut shl := Shlex.new(in_str)
	mut res := []string{}
	for {
		word := shl.next() or { break }
		res << word
	}
	if shl.had_error { return none }
	return res
}
