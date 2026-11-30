module serde_json

// Source: serde_json 1.0.149 src/value/mod.rs and src/number.rs at
// 4f6dbfac79647d032b0997b5ab73022340c6dab7, with arbitrary_precision enabled
// by Codex's exec-server-protocol crate. Number's representation is String.

// Returns true if the Value is a Number. Returns false otherwise.
pub fn (value &Value) is_number() bool {
	return value.kind == .number
}

// Returns true if the Value is a Boolean. Returns false otherwise.
pub fn (value &Value) is_boolean() bool {
	return value.as_bool() != none
}

// If the Number is an integer, represent it as u64 if possible. Returns
// None otherwise. This is the source arbitrary_precision string-parse branch.
pub fn (number &Number) as_u64() ?u64 {
	return parse_rust_u64(&number.n)
}

// Returns true if the Number is an integer between i64::MIN and i64::MAX.
// For any Number on which is_i64 returns true, as_i64 returns the integer.
pub fn (number &Number) is_i64() bool {
	return number.as_i64() != none
}

// Returns true if the Number is an integer between zero and u64::MAX.
// For any Number on which is_u64 returns true, as_u64 returns the integer.
pub fn (number &Number) is_u64() bool {
	return number.as_u64() != none
}

// Returns true if the Number can be represented by f64.
// The arbitrary_precision implementation requires a decimal point or exponent,
// then filters the parsed float for finiteness.
pub fn (number &Number) is_f64() bool {
	for character in number.n {
		if character in [`.`, `e`, `E`] { return number.as_f64() != none }
	}
	return false
}

// Derived Clone, PartialEq and Eq for Number's arbitrary_precision String.
pub fn (number &Number) clone() Number {
	return Number{ n: number.n.clone() }
}

pub fn (number &Number) == (other &Number) bool {
	return number.n == other.n
}

// Rust's derived Hash invokes the caller's String hasher at this boundary.
pub fn (number &Number) hash[H](mut state H) {
	state.write_string(&number.n)
}

// Returns true if the Value is an integer between i64::MIN and i64::MAX.
pub fn (value &Value) is_i64() bool {
	return value.as_i64() != none
}

// Returns true if the Value is an integer between zero and u64::MAX.
pub fn (value &Value) is_u64() bool {
	return value.as_u64() != none
}

// Returns true if the Value is a number that can be represented by f64.
pub fn (value &Value) is_f64() bool {
	if value.kind != .number { return false }
	for character in value.text {
		if character in [`.`, `e`, `E`] { return value.as_f64() != none }
	}
	return false
}

// If the Value is a number, represent it as f64 if possible. Returns None
// otherwise. The Number payload stays borrowed for the conversion.
pub fn (value &Value) as_f64() ?f64 {
	if value.kind != .number { return none }
	return number_text_as_f64(&value.text)
}

// Dependency: Rust 1.95.0, library/core/src/num/mod.rs::from_ascii_radix,
// commit 59807616e1fa2540724bfbac14d7976d7e4a3860. These are its checked loops
// specialized to radix 10 and i64/u64. The short-input unchecked optimization
// is unnecessary at this V boundary; digit/sign checks and checked operations
// follow the source. ParseIntError is discarded by Number's source .ok().
fn parse_rust_i64(text &string) ?i64 {
	if text.len == 0 { return none }
	mut start := 0
	mut positive := true
	if (*text)[0] in [`+`, `-`] {
		if text.len == 1 { return none }
		positive = (*text)[0] == `+`
		start = 1
	}
	mut result := i64(0)
	for index in start .. text.len {
		// The Rust loop issues checked_mul before validating/adding the digit.
		// V has no checked integer intrinsic, so bound the same multiplication.
		if positive {
			if result > i64(9223372036854775807) / 10 { return none }
		} else if result < (i64(-9223372036854775807) - 1) / 10 {
			return none
		}
		result *= 10
		character := (*text)[index]
		if character < `0` || character > `9` { return none }
		digit := i64(character - `0`)
		if positive {
			if result > i64(9223372036854775807) - digit { return none }
			result += digit
		} else {
			if result < (i64(-9223372036854775807) - 1) + digit { return none }
			result -= digit
		}
	}
	return result
}

fn parse_rust_u64(text &string) ?u64 {
	if text.len == 0 { return none }
	mut start := 0
	if (*text)[0] == `+` {
		if text.len == 1 { return none }
		start = 1
	}
	mut result := u64(0)
	for index in start .. text.len {
		if result > ~u64(0) / 10 { return none }
		result *= 10
		character := (*text)[index]
		if character < `0` || character > `9` { return none }
		digit := u64(character - `0`)
		if result > ~u64(0) - digit { return none }
		result += digit
	}
	return result
}
