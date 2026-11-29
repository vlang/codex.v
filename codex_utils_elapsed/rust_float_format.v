module codex_utils_elapsed

// Rust 1.95.0 dependency translation, commit
// 59807616e1fa2540724bfbac14d7976d7e4a3860; see LICENSE-RUST-MIT.
// Sources: core/src/num/flt2dec/mod.rs (fixed formatting, digit layout, signs,
// buffer-size estimate) and core/src/num/fmt.rs (Part and Formatted).
// Borrowed byte slices are allocation-free pointer/length views, backed by the
// caller's buffer. The fixed part array is returned by value, retaining those
// borrows until the final string is assembled.

enum FloatSign {
	minus      // Prints - for negative values.
	minus_plus // Prints - for negative values, + otherwise.
}

enum FloatPartKind {
	zero
	num
	copy
}

// Formatted parts: zero digits, a literal u16 (at most five digits), or a
// verbatim borrowed byte slice.
struct FloatPart {
	kind   FloatPartKind
	count  int
	number u16
	data   &u8 = unsafe { nil }
}

// Returns the exact byte length of a part.
fn (part &FloatPart) len() int {
	return match part.kind {
		.zero, .copy { part.count }
		// Maps checked_ilog10().unwrap_or_default()+1 through V's decimal
		// integer conversion. This unused-by-fixed-format variant allocates
		// a temporary string because V has no integer ilog10 method.
		.num { part.number.str().len }
	}
}

// Writes a part to the supplied buffer. Returns bytes written, or None if the
// buffer is too small. Callers must not depend on partially written bytes.
// offset maps the Rust &mut out[written..] slice without owning a new array.
fn (part &FloatPart) write(mut out []u8, offset int) ?int {
	len := part.len()
	if out.len - offset < len { return none }
	match part.kind {
		.zero {
			for i in 0 .. part.count { out[offset + i] = `0` }
		}
		.num {
			mut value := part.number
			for i := len - 1; i >= 0; i-- {
				out[offset + i] = `0` + u8(value % 10)
				value /= 10
			}
		}
		.copy {
			// copy_from_slice, retaining the source's byte order.
			for i in 0 .. len { out[offset + i] = unsafe { part.data[i] } }
		}
	}
	return len
}

// Formatted result containing a sign ("", "-", or "+") and subsequent parts.
struct FloatFormatted {
	sign       string
	parts      [4]FloatPart
	part_count int
}

// Returns the exact combined byte length.
fn (formatted &FloatFormatted) len() int {
	mut length := formatted.sign.len
	for i in 0 .. formatted.part_count { length += formatted.parts[i].len() }
	return length
}

// Writes all parts. Returns bytes written, or None if the buffer is too small.
// Callers must not depend on partially written bytes after None.
fn (formatted &FloatFormatted) write(mut out []u8) ?int {
	if out.len < formatted.sign.len { return none }
	for i in 0 .. formatted.sign.len { out[i] = formatted.sign[i] }
	mut written := formatted.sign.len
	for i in 0 .. formatted.part_count {
		written += formatted.parts[i].write(mut out, written)?
	}
	return written
}

// Formats 0.<buf> * 10^exp into decimal with at least frac_digits fractional
// digits. If buf already has more fractional digits, print them all; this
// parameter only adds trailing zeroes. Returns the written part count.
fn float_digits_to_dec_parts(buf &[1024]u8, len int, exp i16, frac_digits int, mut parts [4]FloatPart) int {
	assert len > 0
	assert buf[0] > `0`
	// With a last-digit restriction, the buffer is left-padded with virtual
	// zeroes: nzeroes = max(0, exp + frac_digits - len). Then the last digit's
	// position, exp-len-nzeroes, is no more than -frac_digits. Compute nzeroes
	// individually in each case to avoid overflow.
	if exp <= 0 {
		// Decimal point before the digits: [0.][000...000][1234][____].
		minus_exp := -int(exp)
		parts[0] = FloatPart{ kind: .copy, count: 2, data: c'0.' }
		parts[1] = FloatPart{ kind: .zero, count: minus_exp }
		parts[2] = FloatPart{ kind: .copy, count: len, data: unsafe { &buf[0] } }
		if frac_digits > len && frac_digits - len > minus_exp {
			parts[3] = FloatPart{ kind: .zero, count: frac_digits - len - minus_exp }
			return 4 // All four parts are initialized.
		}
		return 3 // All three parts are initialized.
	}
	exponent := int(exp)
	if exponent < len {
		// Decimal point inside the digits: [12][.][34][____].
		parts[0] = FloatPart{ kind: .copy, count: exponent, data: unsafe { &buf[0] } }
		parts[1] = FloatPart{ kind: .copy, count: 1, data: c'.' }
		parts[2] = FloatPart{ kind: .copy, count: len - exponent, data: unsafe { &buf[exponent] } }
		if frac_digits > len - exponent {
			parts[3] = FloatPart{ kind: .zero, count: frac_digits - (len - exponent) }
			return 4
		}
		return 3
	}
	// Decimal point after the digits: [1234][____0000] or [1234][__][.][__].
	parts[0] = FloatPart{ kind: .copy, count: len, data: unsafe { &buf[0] } }
	parts[1] = FloatPart{ kind: .zero, count: exponent - len }
	if frac_digits > 0 {
		parts[2] = FloatPart{ kind: .copy, count: 1, data: c'.' }
		parts[3] = FloatPart{ kind: .zero, count: frac_digits }
		return 4
	}
	return 2
}

// Returns the static sign string: "", "+", or "-".
fn float_determine_sign(sign FloatSign, decoded &FloatFullDecoded, negative bool) string {
	if decoded.kind == .nan { return '' }
	return match sign {
		.minus {
			if negative { '-' } else { '' }
		}
		.minus_plus {
			if negative { '-' } else { '+' }
		}
	}
}

// A crude upper bound for the maximum buffer size from the decoded exponent.
// For exp < 0 it is ceil(log_10(5^-exp * (2^64-1))); otherwise it is
// ceil(log_10(2^exp * (2^64-1))). This is less than 20 + (1+exp*log_10(x)).
// Using log_10(2) < 5/16 and log_10(5) < 12/16 suffices.
// Exact formatting may request enormous precision (e.g. 30,000 digits), but
// the remainder will be zeroes, so we need not allocate all those digits up
// front. 826 buffer bytes suffice for f64; the true worst case is 770 bytes
// when exp = -1074.
fn float_estimate_max_buf_len(exp i16) int {
	return 21 + (((if exp < 0 { -12 } else { 5 }) * int(exp)) >> 4)
}

// Formats a floating-point number with exactly frac_digits fractional digits.
// The byte buffer is scratch, and the parts borrow its initialized output.
// The original generic callback is instantiated with Dragon's format_exact.
// A roughly 1,000-byte buffer suffices even when requested precision is huge;
// at least four parts are needed, e.g. [sign][0.][0000][2][0000].
fn float_to_exact_fixed_str(value f64, sign_option FloatSign, frac_digits int, mut buf [1024]u8) FloatFormatted {
	negative, full_decoded := float_decode(value)
	sign := float_determine_sign(sign_option, &full_decoded, negative)
	mut parts := [4]FloatPart{}
	match full_decoded.kind {
		.nan {
			parts[0] = FloatPart{ kind: .copy, count: 3, data: c'NaN' }
			return FloatFormatted{ sign: sign, parts: parts, part_count: 1 }
		}
		.infinite {
			parts[0] = FloatPart{ kind: .copy, count: 3, data: c'inf' }
			return FloatFormatted{ sign: sign, parts: parts, part_count: 1 }
		}
		.zero {
			if frac_digits > 0 {
				// [0.][0000].
				parts[0] = FloatPart{ kind: .copy, count: 2, data: c'0.' }
				parts[1] = FloatPart{ kind: .zero, count: frac_digits }
				return FloatFormatted{ sign: sign, parts: parts, part_count: 2 }
			}
			parts[0] = FloatPart{ kind: .copy, count: 1, data: c'0' }
			return FloatFormatted{ sign: sign, parts: parts, part_count: 1 }
		}
		.finite {
			maxlen := float_estimate_max_buf_len(full_decoded.finite.exp)
			assert buf.len >= maxlen
			// frac_digits can be ridiculously large. Digit generation ends
			// earlier because maxlen strictly limits it.
			limit := if frac_digits < 0x8000 { -i16(frac_digits) } else { i16(-32768) }
			len, exp := float_format_exact(&full_decoded.finite, mut buf, maxlen, limit)
			if exp <= limit {
				// The restriction could not be met; render like zero regardless
				// of exp. When final rounding-up meets it, exp=limit+1 instead,
				// which is a regular case.
				assert len == 0
				if frac_digits > 0 {
					// [0.][0000].
					parts[0] = FloatPart{ kind: .copy, count: 2, data: c'0.' }
					parts[1] = FloatPart{ kind: .zero, count: frac_digits }
					return FloatFormatted{ sign: sign, parts: parts, part_count: 2 }
				}
				parts[0] = FloatPart{ kind: .copy, count: 1, data: c'0' }
				return FloatFormatted{ sign: sign, parts: parts, part_count: 1 }
			}
			count := float_digits_to_dec_parts(&buf, len, exp, frac_digits, mut parts)
			return FloatFormatted{ sign: sign, parts: parts, part_count: count }
		}
	}
}

// Rust core::fmt::float::float_to_decimal_common_exact allocates the 1,024-byte
// scratch buffer and writes formatted parts. Elapsed uses no field width or
// padding, so Formatted::write assembles the same ASCII output directly.
fn float_fixed_string(value f64, sign FloatSign, precision int) string {
	mut buf := [1024]u8{} // Enough for f32 and f64.
	formatted := float_to_exact_fixed_str(value, sign, precision, mut buf)
	mut out := []u8{len: formatted.len()}
	written := formatted.write(mut out) or { panic('formatted buffer is too small') }
	assert written == out.len
	// Both digit generation and the formatter produce only ASCII characters.
	return out.bytestr()
}
