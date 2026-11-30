// Copyright 2015 Nicholas Allegra (comex).
// Licensed under the Apache License, Version 2.0 <https://www.apache.org/licenses/LICENSE-2.0> or
// the MIT license <https://opensource.org/licenses/MIT>, at your option. This file may not be
// copied, modified, or distributed except according to those terms.

// Escape strings for POSIX shells. Same idea as (but implementation not directly
// based on) the Python shlex module.
//
// Warning: the try_quote/try_join family of APIs does not quote control
// characters (because they cannot be quoted portably).
//
// This is fully safe in noninteractive contexts, like shell scripts and `sh -c`
// arguments (or even scripts sourced from interactive shells).
//
// But if you are quoting for human consumption, keep in mind that ugly inputs
// produce ugly outputs (which may not be copy-pastable).
//
// And if by chance you are piping the output of try_quote/try_join directly to
// the stdin of an interactive shell, stop, because control characters can lead
// to arbitrary command injection.
//
// For more information, including more minor issues, see quoting_warning.md.
//
// Compatibility: upstream quoting tries to be compatible with any
// POSIX-compatible shell; it tests Bash, Zsh, Dash, Busybox Ash, and mksh, plus
// Fish (which is not POSIX-compatible but close enough). It also aims to be
// compatible with Python shlex and C wordexp.
module shlex

// Direct translation of the quoting declarations in shlex 1.3.0, src/lib.rs and
// src/bytes.rs, commit 4a0724b0b62ef715467875b040a890ce75a8a829. V strings retain
// arbitrary bytes, so the Rust string wrapper and byte quoter share one V type.
// The matching tokenizer is translated in lexer.v. The borrowed byte-view
// struct below represents &[u8] slices without allocating or consuming strings.

// Errors from Quoter.quote, Quoter.join, etc. (including the Rust byte APIs).
//
// By default, the only error that can be returned is QuoteError::Nul. If you
// call allow_nul(true), then no errors can be returned at all. Any error variants
// added in the future will not be enabled by default; they will be enabled
// through corresponding non-default Quoter options.
//
// ...In theory. In the unlikely event that additional classes of inputs are
// discovered that, like NUL bytes, are fundamentally unsafe to quote even for
// noninteractive shells, upstream will mitigate the risk by adding corresponding
// QuoteError variants that are enabled by default.
pub enum QuoteErrorKind {
	// The input contained a NUL byte. In most cases, shells fundamentally cannot
	// handle strings containing NUL bytes, no matter how they are quoted. But if
	// you're sure you can handle them, allow_nul(true) lets them pass through.
	nul
}

pub struct QuoteError {
pub:
	kind QuoteErrorKind
}

pub fn (err &QuoteError) msg() string {
	return match err.kind {
		.nul { 'cannot shell-quote string containing nul byte' }
	}
}

pub fn (err &QuoteError) code() int {
	return 0
}

pub fn (err &QuoteError) str() string {
	return err.msg()
}

// Rust's derived Debug differs from Display: the unit variant is named Nul.
pub fn (err &QuoteError) debug_fmt[F](mut formatter F) ! {
	name := 'Nul'
	formatter.write_str(&name)!
}

// The single fieldless variant is Copy; V's resource-free value and equality
// retain Copy/PartialEq/Eq. These methods expose the remaining derived traits.
pub fn (err &QuoteError) clone() QuoteError {
	return QuoteError{ kind: err.kind }
}

pub fn (err &QuoteError) cmp(other &QuoteError) int {
	return 0
}

pub fn (err &QuoteError) partial_cmp(other &QuoteError) ?int {
	return err.cmp(other)
}

pub fn (err &QuoteError) < (other &QuoteError) bool {
	return err.cmp(other) < 0
}

// Rust 1.95.0's derive(Hash) omits the discriminant for an enum with exactly
// one fieldless variant, then hashes its zero fields: it makes no hasher calls.
// See rustc_builtin_macros/src/deriving/{generic/mod,hash}.rs at toolchain commit
// 59807616e1fa2540724bfbac14d7976d7e4a3860. This is intentionally not a hash algorithm.
pub fn (err &QuoteError) hash[H](mut state H) {
}

// The source's empty std::error::Error implementation keeps source()'s default.
pub fn (err &QuoteError) source() ?IError {
	return none
}

// A configurable quoting interface. try_quote and try_join use its defaults.
// The string wrapper's inner byte Quoter is merged here; its sole setting and
// all byte-level strategy branches are retained.
pub struct Quoter {
	allow_nul_bytes bool
	// TODO: more options
}

// Create a new Quoter with default settings.
pub fn Quoter.new() Quoter {
	return Quoter{}
}

// Set whether to allow NUL bytes. By default they produce QuoteError::Nul.
pub fn (quoter Quoter) allow_nul(allow bool) Quoter {
	return Quoter{ allow_nul_bytes: allow }
}

// Explicit equivalent of the source's derived Clone; Quoter has no resources.
pub fn (quoter &Quoter) clone() Quoter {
	return Quoter{ allow_nul_bytes: quoter.allow_nul_bytes }
}

// Rust derives Debug for both the outer and inner Quoter.
pub fn (quoter &Quoter) str() string {
	return 'Quoter { inner: Quoter { allow_nul: ${quoter.allow_nul_bytes} } }'
}

// The merged byte quoter needs a borrowed view for its separate derived Debug.
// The Rust From<bytes::Quoter>/From<Quoter> conversions are identity mappings
// because both source types share this V representation.
pub struct ByteQuoterDebug {
	owner &Quoter
}

pub fn (quoter &Quoter) debug_fmt[F](mut formatter F) ! {
	type_name := 'Quoter'
	field := 'inner'
	inner := ByteQuoterDebug{ owner: quoter }
	formatter.debug_struct_field1_finish(&type_name, &field, &inner)!
}

pub fn (quoter &ByteQuoterDebug) debug_fmt[F](mut formatter F) ! {
	type_name := 'Quoter'
	field := 'allow_nul'
	formatter.debug_struct_field1_finish(&type_name, &field, &quoter.owner.allow_nul_bytes)!
}

// Quote an iterable of words and separate consecutive words by a single space.
// Rust's IntoIterator<Item=&str> is represented by a borrowed V string array.
pub fn (quoter &Quoter) join(words &[]string) !string {
	mut quoted := []string{cap: words.len}
	for index in 0 .. words.len {
		quoted << quoter.quote(&(*words)[index])!
	}
	// Safety: given valid UTF-8, byte quoting always produces valid UTF-8.
	return quoted.join(' ')
}

// Given a word, return a string suitable to encode it as a shell argument.
// Valid UTF-8 stays valid: this only inserts ASCII before/after existing ASCII,
// or returns two single quotes for empty input. Multibyte bytes are unchanged.
//
// Rust can return a borrowed Cow on the empty/unquoted paths. V returns a string
// value, adding an owned allocation when returning a borrowed input slice.
pub fn (quoter &Quoter) quote(input &string) !string {
	if input.len == 0 {
		// Empty string. Special case that isn't meaningful as only part of a word.
		return "''"
	}
	if !quoter.allow_nul_bytes {
		for index in 0 .. input.len {
			if (*input)[index] == 0 {
				return QuoteError{ kind: .nul }
			}
		}
	}
	mut in_bytes := QuoteBytes{ input: input, len: input.len }
	mut out := []u8{}
	for in_bytes.len != 0 {
		// Pick a quoting strategy for some prefix of the input. Normally this
		// covers the entire input, but in some cases we might need to divide
		// the input into multiple chunks that are quoted differently.
		cur_len, strategy := quoting_strategy(in_bytes)
		if cur_len == in_bytes.len && strategy == .unquoted && out.len == 0 {
			// Entire string is unquoted. Rust reuses its borrowed allocation;
			// V needs an owned result because it cannot return Cow<&str>.
			return (*input)[in_bytes.start..in_bytes.start + in_bytes.len].clone()
		}
		cur_chunk := QuoteBytes{ input: input, start: in_bytes.start, len: cur_len }
		rest := QuoteBytes{ input: input, start: in_bytes.start + cur_len, len: in_bytes.len - cur_len }
		assert rest.len < in_bytes.len // no infinite loop
		in_bytes = rest
		append_quoted_chunk(mut out, cur_chunk, strategy)
	}
	// V's bytestr constructs an owned string, where Rust transfers Vec storage.
	return out.bytestr()
}

struct QuoteBytes {
	input &string
	start int
	len   int
}

enum QuotingStrategy {
	// No quotes or backslash escapes. If escapes would be needed, use another strategy.
	unquoted
	// Single quoted.
	single_quoted
	// Double quoted, potentially with backslash escapes.
	double_quoted
	// TODO: add $'xxx' and "$(printf 'xxx')" styles
}

// Is this ASCII byte okay to emit unquoted?
fn unquoted_ok(c u8) bool {
	return match c {
		// Allowed characters:
		`+`, `-`, `.`, `/`, `:`, `@`, `]`, `_`, `0`...`9`, `A`...`Z`, `a`...`z` { true }
		// Non-allowed characters:
		// POSIX: quote | & ; < > ( ) $ ` \ " ' space tab newline to represent themselves.
		// Under certain circumstances, * ? [ # ~ = % also require quoting.
		// Brace expansion: { and } ought to be in POSIX's list; see
		// https://www.austingroupbugs.net/view.php?id=1193.
		// Quote comma in the odd case of embedding a quoted string in a brace
		// expansion, such as format!("echo foo{{a,b,{}}}", shlex::quote(s)).
		// CR is allowed in real shells but Python shlex treats it as a separator;
		// interactive mode might translate it to LF.
		// ! and ^ are special interactively; see quoting_warning.md.
		// NUL and control characters are disallowed too.
		`|`, `&`, `;`, `<`, `>`, `(`, `)`, `$`, `\x60`, `\\`, `"`, `'`, ` `,
		`*`, `?`, `[`, `#`, `~`, `=`, `%`, `{`, `}`, `,`, `!`, `^`, 0...31, 127 {
			false
		}
		else {
			// Unreachable: this function is only called for ASCII. Non-ASCII
			// bytes are handled separately by quoting_strategy. Rust's old
			// const-fn compatibility used this recursive unreachable branch.
			unquoted_ok(c)
		}
	}
	// Note: the logic for quoting comma might suggest that '..' should also be
	// quoted as a special case of brace expansion. It is unnecessary. Three cases:
	//
	// 1. The user wants comma-based brace expansion, but the untrusted quoted
	//    string contains '..', so they get something like {foo,bar,3..5}.
	//    That is safe: Bash and Zsh expand this to foo bar 3..5 rather than
	//    foo bar 3 4 5. The presence of commas disables sequence expression expansion.
	//
	// 2. The user wants comma-based brace expansion where the braces contain a
	//    variable number of quoted strings and nothing else. There is exactly one
	//    string, containing '..', so they get something like {3..5}.
	//    This expands as an unintended sequence expression, but such a caller is
	//    already buggy. If the untrusted string did not contain ',' or '..', the
	//    resulting {foo} would be interpreted as the literal {foo}, not expanded
	//    to foo.
	//
	// 3. The user wants a sequence expression, supplying an untrusted string as
	//    an endpoint or increment. That makes no sense because the endpoints can
	//    only be numbers or single letters.
}

// Optimized version of unquoted_ok. Rust's constant u128 bit mask is represented
// as two u64 halves, generated from its same ASCII predicate. The source's
// mask-generation loop sets bit c iff unquoted_ok(c), for every c in 0..<128.
fn unquoted_ok_fast(c u8) bool {
	mask := if c < 64 { u64(0x07ffe80000000000) } else { u64(0x07fffffea7ffffff) }
	return ((mask >> (c % 64)) & 1) != 0
}

// Is this ASCII byte okay to emit in single quotes?
fn single_quoted_ok(c u8) bool {
	return match c {
		// No single quotes in single quotes.
		`'` { false }
		// Work around a Bash bug: ^ must immediately follow an opening quote.
		`^` { false }
		// POSIX makes backslashes literal in single quotes, but Fish treats them
		// as escapes. Double quotes achieve Fish compatibility, so ban them here.
		`\\` { false }
		else { true }
	}
}

// Is this ASCII byte okay to emit in double quotes?
fn double_quoted_ok(c u8) bool {
	return match c {
		// Python shlex incorrectly leaves backslashes before ` and $ inside
		// double quotes even though POSIX requires stripping them.
		`\x60`, `$` { false }
		// ! and ^ are special in interactive mode; see quoting_warning.md.
		`!`, `^` { false }
		else { true }
	}
}

// Return a strategy covering a prefix of the input, and that prefix's size.
// Precondition: input is nonempty. Postcondition: returned size is nonzero.
fn quoting_strategy(in_bytes QuoteBytes) (int, QuotingStrategy) {
	unquoted := u8(1)
	single_quoted := u8(2)
	double_quoted := u8(4)
	mut prev_ok := single_quoted | double_quoted | unquoted
	mut i := 0
	if (*in_bytes.input)[in_bytes.start] == `^` {
		// Work around Bash's bug: ^ must immediately follow an opening single quote.
		prev_ok = single_quoted
		i = 1
	}
	for i < in_bytes.len {
		c := (*in_bytes.input)[in_bytes.start + i]
		mut cur_ok := prev_ok
		if c >= 0x80 {
			// Normally non-ASCII characters should not require quoting, but see
			// quoting_warning.md about \xa0. For now treat every non-ASCII byte
			// as requiring quotes. This also keeps things safe in the off-chance
			// of a legacy 8-bit locale with more characters satisfying isblank.
			cur_ok &= ~unquoted
		} else {
			if !unquoted_ok_fast(c) {
				cur_ok &= ~unquoted
			}
			if !single_quoted_ok(c) {
				cur_ok &= ~single_quoted
			}
			if !double_quoted_ok(c) {
				cur_ok &= ~double_quoted
			}
		}
		if cur_ok == 0 {
			// No strategy can cover previous characters and this one. End the
			// chunk before this character; the caller will process the rest.
			break
		}
		prev_ok = cur_ok
		i++
	}
	// Pick the best allowed strategy.
	strategy := if prev_ok & unquoted != 0 {
		QuotingStrategy.unquoted
	} else if prev_ok & single_quoted != 0 {
		QuotingStrategy.single_quoted
	} else if prev_ok & double_quoted != 0 {
		QuotingStrategy.double_quoted
	} else {
		panic('unreachable')
	}
	assert i > 0
	return i, strategy
}

fn append_quoted_chunk(mut out []u8, cur_chunk QuoteBytes, strategy QuotingStrategy) {
	match strategy {
		.unquoted {
			for i in 0 .. cur_chunk.len {
				out << (*cur_chunk.input)[cur_chunk.start + i]
			}
		}
		.single_quoted {
			out << `'`
			for i in 0 .. cur_chunk.len {
				out << (*cur_chunk.input)[cur_chunk.start + i]
			}
			out << `'`
		}
		.double_quoted {
			out << `"`
			for i in 0 .. cur_chunk.len {
				c := (*cur_chunk.input)[cur_chunk.start + i]
				if c in [`$`, `\x60`, `"`, `\\`] {
					// Add a preceding backslash. $ and ` should not reach here
					// because they fail double_quoted_ok.
					out << `\\`
				}
				// Add the character itself.
				out << c
			}
			out << `"`
		}
	}
}

// Quote words separated by one space, allowing NUL as in the deprecated Rust
// join. Equivalent to Quoter.new().allow_nul(true).join(words).unwrap(); that
// configuration never returns an error. Prefer try_join to reject NUL bytes.
pub fn join(words &[]string) string {
	return Quoter.new().allow_nul(true).join(words) or { panic(err) }
}

// Quote words separated by one space using defaults. Only QuoteError::Nul can
// be returned. Equivalent to Quoter.new().join(words).
pub fn try_join(words &[]string) !string {
	return Quoter.new().join(words)
}

// Quote a single word, allowing NUL as in the deprecated Rust quote.
// Equivalent to Quoter.new().allow_nul(true).quote(input).unwrap(); that
// configuration never returns an error. Prefer try_quote to reject NUL bytes.
pub fn quote(input &string) string {
	return Quoter.new().allow_nul(true).quote(input) or { panic(err) }
}

// Quote a single word using defaults. Only QuoteError::Nul can be returned.
// Equivalent to Quoter.new().quote(input).
pub fn try_quote(input &string) !string {
	return Quoter.new().quote(input)
}
