module base64

import encoding.base64 as encoding_base64

// STUB: base64 0.22.1's URL_SAFE_NO_PAD engine, used by codex-login.
pub struct UrlSafeNoPad {}

// STUB: the source engine uses the URL alphabet, requires absent padding, and
// rejects nonzero unused trailing bits. V's permissive decoder alone cannot do so.
pub const url_safe_no_pad = UrlSafeNoPad{}

// STUB: base64::DecodeError's four payload variants.
pub enum DecodeErrorKind {
	invalid_byte
	invalid_length
	invalid_last_symbol
	invalid_padding
}

// STUB: explicit tagged error preserves base64's byte offsets and invalid symbol.
pub struct DecodeError {
pub:
	kind         DecodeErrorKind
	index        int
	symbol       u8
	input_length int
}

// STUB: base64::DecodeError's Display implementation.
pub fn (err &DecodeError) msg() string {
	return match err.kind {
		.invalid_byte { 'Invalid symbol ${err.symbol}, offset ${err.index}.' }
		.invalid_length { 'Invalid input length: ${err.input_length}' }
		.invalid_last_symbol { 'Invalid last symbol ${err.symbol}, offset ${err.index}.' }
		.invalid_padding { 'Invalid padding' }
	}
}

// STUB: base64::DecodeError implements V's error interface without OS error codes.
pub fn (err &DecodeError) code() int {
	return 0
}

// STUB: base64::DecodeError's concrete Display uses the same error text.
pub fn (err &DecodeError) str() string {
	return err.msg()
}

// STUB: the source engine's URL-safe alphabet lookup.
fn url_safe_morsel(symbol u8) int {
	return match symbol {
		`A`...`Z` { int(symbol - `A`) }
		`a`...`z` { int(symbol - `a`) + 26 }
		`0`...`9` { int(symbol - `0`) + 52 }
		`-` { 62 }
		`_` { 63 }
		else { -1 }
	}
}

// STUB: base64::Engine::decode validates exactly the pinned engine's padding,
// alphabet, length, trailing bits, and error precedence before allocating bytes.
pub fn (engine UrlSafeNoPad) decode(input &string) ![]u8 {
	_ = engine
	remainder := input.len % 4
	if remainder == 1 {
		last := (*input)[input.len - 1]
		if last != `=` && url_safe_morsel(last) < 0 {
			return DecodeError{ kind: .invalid_byte, index: input.len - 1, symbol: last }
		}
	}
	complete := if remainder == 0 {
		if input.len >= 4 { input.len - 4 } else { 0 }
	} else {
		input.len - remainder
	}
	for index in 0 .. complete {
		symbol := (*input)[index]
		if url_safe_morsel(symbol) < 0 {
			return DecodeError{ kind: .invalid_byte, index: index, symbol: symbol }
		}
	}
	mut padding := 0
	mut first_padding := 0
	mut count := 0
	mut last_symbol := u8(0)
	mut last_morsel := 0
	for index in complete .. input.len {
		symbol := (*input)[index]
		if symbol == `=` {
			if index - complete < 2 {
				return DecodeError{ kind: .invalid_byte, index: index, symbol: symbol }
			}
			if padding == 0 {
				first_padding = index
			}
			padding++
			continue
		}
		if padding > 0 {
			return DecodeError{ kind: .invalid_byte, index: first_padding, symbol: `=` }
		}
		last_morsel = url_safe_morsel(symbol)
		if last_morsel < 0 {
			return DecodeError{ kind: .invalid_byte, index: index, symbol: symbol }
		}
		last_symbol = symbol
		count++
	}
	if input.len > 0 && count < 2 {
		return DecodeError{ kind: .invalid_length, input_length: complete + count }
	}
	if padding > 0 {
		return DecodeError{ kind: .invalid_padding }
	}
	if (count == 2 && last_morsel & 15 != 0) || (count == 3 && last_morsel & 3 != 0) {
		return DecodeError{ kind: .invalid_last_symbol, index: complete + count - 1, symbol: last_symbol }
	}
	// The standard-library API consumes its string; the source engine borrows it.
	return encoding_base64.url_decode(input.clone())
}

// STUB: base64::Engine::encode borrows bytes and returns an owned URL-safe string.
pub fn (engine UrlSafeNoPad) encode(input &[]u8) string {
	_ = engine
	// V's encoder takes a value parameter, so preserve the source's shared slice.
	return encoding_base64.url_encode(input.clone())
}
