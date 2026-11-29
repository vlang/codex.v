module uuid

// Source: uuid 1.20.0 src/fmt.rs. Adapters for alternative string formats.
// Copyright 2013-2014 The Rust Project Developers.
// Copyright 2018 The Uuid Project Developers.
// Licensed under Apache-2.0 OR MIT; see LICENSE-APACHE and LICENSE-MIT.

pub fn (value Uuid) str() string { return value.lower_hex() }

pub fn (value Uuid) into_string() string { return value.str() }

pub fn (value Uuid) lower_hex() string { return value.hyphenated().lower_hex() }

pub fn (value Uuid) upper_hex() string { return value.hyphenated().upper_hex() }

pub fn (value Uuid) display_fmt[F](mut formatter F) ! { value.lower_hex_fmt(mut formatter)! }

pub fn (value Uuid) debug_fmt[F](mut formatter F) ! { value.lower_hex_fmt(mut formatter)! }

pub fn (value Uuid) lower_hex_fmt[F](mut formatter F) ! {
	value.hyphenated().lower_hex_fmt(mut formatter)!
}

pub fn (value Uuid) upper_hex_fmt[F](mut formatter F) ! {
	value.hyphenated().upper_hex_fmt(mut formatter)!
}

pub fn (value Variant) str() string {
	return match value {
		.ncs { 'NCS' }
		.rfc4122 { 'RFC4122' }
		.microsoft { 'Microsoft' }
		.future { 'Future' }
	}
}

// Format a Uuid as a hyphenated string, like 67e55044-10b1-426f-9247-bb680e5fe0c8.
pub struct Hyphenated {
	value Uuid
}

// Format a Uuid as a simple string, like 67e5504410b1426f9247bb680e5fe0c8.
pub struct Simple {
	value Uuid
}

// Format a Uuid as a URN string, like urn:uuid:67e55044-10b1-426f-9247-bb680e5fe0c8.
pub struct Urn {
	value Uuid
}

// Format a Uuid as a braced hyphenated string, like {67e55044-10b1-426f-9247-bb680e5fe0c8}.
pub struct Braced {
	value Uuid
}

const upper_hex_digits = [u8(`0`), `1`, `2`, `3`, `4`, `5`, `6`, `7`, `8`, `9`, `A`, `B`, `C`,
	`D`, `E`, `F`]!
const lower_hex_digits = [u8(`0`), `1`, `2`, `3`, `4`, `5`, `6`, `7`, `8`, `9`, `a`, `b`, `c`,
	`d`, `e`, `f`]!

fn format_simple(src &[16]u8, upper bool) [32]u8 {
	lut := if upper { upper_hex_digits } else { lower_hex_digits }
	mut dst := [32]u8{}
	mut i := 0
	for i < 16 {
		x := src[i]
		dst[i * 2] = lut[x >> 4]
		dst[i * 2 + 1] = lut[x & 0x0f]
		i++
	}
	return dst
}

fn format_hyphenated(src &[16]u8, upper bool) [36]u8 {
	lut := if upper { upper_hex_digits } else { lower_hex_digits }
	groups := [[0, 8]!, [9, 13]!, [14, 18]!, [19, 23]!, [24, 36]!]!
	mut dst := [36]u8{}
	mut group_idx := 0
	mut i := 0
	for group_idx < 5 {
		start, end := groups[group_idx][0], groups[group_idx][1]
		mut j := start
		for j < end {
			x := src[i]
			i++
			dst[j] = lut[x >> 4]
			dst[j + 1] = lut[x & 0x0f]
			j += 2
		}
		if group_idx < 4 { dst[end] = `-` }
		group_idx++
	}
	return dst
}

// Rust returns a mutable str borrow into the written prefix. V has no borrowed
// string return: bytestr creates an owned string after the same buffer mutation.
// The prefix slice retains the source's panic for an undersized buffer.
fn encode_simple(src &[16]u8, mut buffer []u8, upper bool) string {
	mut buf := unsafe { buffer[..simple_length] }
	encoded := format_simple(src, upper)
	for i, value in encoded { buf[i] = value }
	// SAFETY: the encoded buffer contains ASCII.
	return buf.bytestr()
}

fn encode_hyphenated(src &[16]u8, mut buffer []u8, upper bool) string {
	mut buf := unsafe { buffer[..hyphenated_length] }
	encoded := format_hyphenated(src, upper)
	for i, value in encoded { buf[i] = value }
	// SAFETY: the encoded buffer contains ASCII.
	return buf.bytestr()
}

fn encode_braced(src &[16]u8, mut buffer []u8, upper bool) string {
	mut buf := unsafe { buffer[..braced_length] }
	// The source's repr(C) Braced byte layout is copied field by field.
	buf[0] = `{`
	encoded := format_hyphenated(src, upper)
	for i, value in encoded { buf[i + 1] = value }
	buf[37] = `}`
	// SAFETY: the encoded buffer contains ASCII.
	return buf.bytestr()
}

fn encode_urn(src &[16]u8, mut buffer []u8, upper bool) string {
	mut buf := unsafe { buffer[..urn_length] }
	prefix := 'urn:uuid:'
	for i in 0 .. 9 { buf[i] = prefix[i] }
	encoded := format_hyphenated(src, upper)
	for i, value in encoded { buf[i + 9] = value }
	// SAFETY: the encoded buffer contains ASCII.
	return buf.bytestr()
}

// Get an owned Hyphenated formatter. Both values have Rust Copy semantics.
// Get a [`Hyphenated`] formatter.
pub fn (value Uuid) hyphenated() Hyphenated { return Hyphenated{ value: value } }

// Get a borrowed Hyphenated formatter. Both transparent layouts contain one Uuid.
// Get a borrowed [`Hyphenated`] formatter.
pub fn (value &Uuid) as_hyphenated() &Hyphenated { return unsafe { &Hyphenated(value) } }

// The length of a hyphenated Uuid string.
pub const hyphenated_length = 36

// Creates a Hyphenated from a Uuid.
// Creates a [`Hyphenated`] from a [`Uuid`].
//
// [`Uuid`]: ../struct.Uuid.html
// [`Hyphenated`]: struct.Hyphenated.html
pub fn Hyphenated.from_uuid(value Uuid) Hyphenated { return Hyphenated{ value: value } }

// Writes lower-case bytes into buffer, leaving its trailing contents unchanged.
// Panics if buffer has fewer than 36 bytes. The returned string owns its
// contents in V, adapting the source's mutable string-slice borrow.
// Writes the [`Uuid`] as a lower-case hyphenated string to
// `buffer`, and returns an owned V string containing the encoded UUID.
// Rust returns a mutable subslice of the same buffer; V cannot return that borrow.
//
// This is slightly more efficient than using the formatting
// infrastructure as it avoids virtual calls, and may avoid
// double buffering.
//
// [`Uuid`]: ../struct.Uuid.html
//
// # Panics
//
// Panics if the buffer is not large enough: it must have length at least
// [`LENGTH`]. [`Uuid::encode_buffer`] can be used to get a
// sufficiently-large temporary buffer.
//
// [`LENGTH`]: #associatedconstant.LENGTH
// [`Uuid::encode_buffer`]: ../struct.Uuid.html#method.encode_buffer
//
// # Examples
//
// ```rust
// use uuid::Uuid;
//
// fn main() -> Result<(), uuid::Error> {
//     let uuid = Uuid::parse_str("936DA01f9abd4d9d80c702af85c822a8")?;
//
//     // the encoded portion is returned
//     assert_eq!(
//         uuid.hyphenated()
//             .encode_lower(&mut Uuid::encode_buffer()),
//         "936da01f-9abd-4d9d-80c7-02af85c822a8"
//     );
//
//     // the buffer is mutated directly, and trailing contents remains
//     let mut buf = [b'!'; 40];
//     uuid.hyphenated().encode_lower(&mut buf);
//     assert_eq!(
//         &buf as &[_],
//         b"936da01f-9abd-4d9d-80c7-02af85c822a8!!!!" as &[_]
//     );
//
//     Ok(())
// }
// ```
// */
pub fn (value Hyphenated) encode_lower(mut buffer []u8) string {
	return encode_hyphenated(&value.value.bytes, mut buffer, false)
}

// Writes upper-case bytes into buffer, leaving its trailing contents unchanged.
// Panics if buffer has fewer than 36 bytes. The returned string owns its
// contents in V, adapting the source's mutable string-slice borrow.
// Writes the [`Uuid`] as an upper-case hyphenated string to
// `buffer`, and returns an owned V string containing the encoded UUID.
// Rust returns a mutable subslice of the same buffer; V cannot return that borrow.
//
// This is slightly more efficient than using the formatting
// infrastructure as it avoids virtual calls, and may avoid
// double buffering.
//
// [`Uuid`]: ../struct.Uuid.html
//
// # Panics
//
// Panics if the buffer is not large enough: it must have length at least
// [`LENGTH`]. [`Uuid::encode_buffer`] can be used to get a
// sufficiently-large temporary buffer.
//
// [`LENGTH`]: #associatedconstant.LENGTH
// [`Uuid::encode_buffer`]: ../struct.Uuid.html#method.encode_buffer
//
// # Examples
//
// ```rust
// use uuid::Uuid;
//
// fn main() -> Result<(), uuid::Error> {
//     let uuid = Uuid::parse_str("936da01f9abd4d9d80c702af85c822a8")?;
//
//     // the encoded portion is returned
//     assert_eq!(
//         uuid.hyphenated()
//             .encode_upper(&mut Uuid::encode_buffer()),
//         "936DA01F-9ABD-4D9D-80C7-02AF85C822A8"
//     );
//
//     // the buffer is mutated directly, and trailing contents remains
//     let mut buf = [b'!'; 40];
//     uuid.hyphenated().encode_upper(&mut buf);
//     assert_eq!(
//         &buf as &[_],
//         b"936DA01F-9ABD-4D9D-80C7-02AF85C822A8!!!!" as &[_]
//     );
//
//     Ok(())
// }
// ```
// */
pub fn (value Hyphenated) encode_upper(mut buffer []u8) string {
	return encode_hyphenated(&value.value.bytes, mut buffer, true)
}

// Get a reference to the underlying Uuid.
// Get a reference to the underlying [`Uuid`].
//
// # Examples
//
// ```rust
// use uuid::Uuid;
//
// let hyphenated = Uuid::nil().hyphenated();
// assert_eq!(*hyphenated.as_uuid(), Uuid::nil());
// ```
pub fn (value &Hyphenated) as_uuid() &Uuid { return &value.value }

// Consumes the formatter, returning the underlying Uuid.
// Consumes the [`Hyphenated`], returning the underlying [`Uuid`].
//
// # Examples
//
// ```rust
// use uuid::Uuid;
//
// let hyphenated = Uuid::nil().hyphenated();
// assert_eq!(hyphenated.into_uuid(), Uuid::nil());
// ```
pub fn (value Hyphenated) into_uuid() Uuid { return value.value }

pub fn Hyphenated.from_str(input &string) !Hyphenated {
	parsed := parse_hyphenated(string_view(input)) or {
		if err is InvalidUuid { return err.into_err() }
		return err
	}
	return Hyphenated.from_uuid(Uuid.from_bytes(parsed))
}

// Expanded from src/fmt.rs::impl_fmt_traits / impl_fmt_from.
pub fn (value Hyphenated) str() string { return value.lower_hex() }

pub fn (value Hyphenated) lower_hex() string {
	mut buffer := []u8{len: hyphenated_length}
	return value.encode_lower(mut buffer)
}

pub fn (value Hyphenated) upper_hex() string {
	mut buffer := []u8{len: hyphenated_length}
	return value.encode_upper(mut buffer)
}

pub fn (value Hyphenated) display_fmt[F](mut formatter F) ! { value.lower_hex_fmt(mut formatter)! }

pub fn (value Hyphenated) lower_hex_fmt[F](mut formatter F) ! {
	text := value.lower_hex()
	formatter.write_str(&text)!
}

pub fn (value Hyphenated) upper_hex_fmt[F](mut formatter F) ! {
	text := value.upper_hex()
	formatter.write_str(&text)!
}

pub fn (value &Hyphenated) as_ref() &Uuid { return &value.value }

pub fn (value &Hyphenated) borrow() &Uuid { return &value.value }

pub fn (value Hyphenated) clone() Hyphenated { return value }

pub fn Hyphenated.default() Hyphenated { return Hyphenated{} }

pub fn (value Hyphenated) hash[H](mut state H) { value.value.hash(mut state) }

pub fn (left Hyphenated) < (right Hyphenated) bool {
	return left.value < right.value
}

// Get an owned Simple formatter. Both values have Rust Copy semantics.
// Get a [`Simple`] formatter.
pub fn (value Uuid) simple() Simple { return Simple{ value: value } }

// Get a borrowed Simple formatter. Both transparent layouts contain one Uuid.
// Get a borrowed [`Simple`] formatter.
pub fn (value &Uuid) as_simple() &Simple { return unsafe { &Simple(value) } }

// The length of a simple Uuid string.
pub const simple_length = 32

// Creates a Simple from a Uuid.
// Creates a [`Simple`] from a [`Uuid`].
//
// [`Uuid`]: ../struct.Uuid.html
// [`Simple`]: struct.Simple.html
pub fn Simple.from_uuid(value Uuid) Simple { return Simple{ value: value } }

// Writes lower-case bytes into buffer, leaving its trailing contents unchanged.
// Panics if buffer has fewer than 32 bytes. The returned string owns its
// contents in V, adapting the source's mutable string-slice borrow.
// Writes the [`Uuid`] as a lower-case simple string to `buffer`,
// and returns an owned V string containing the encoded UUID.
// Rust returns a mutable subslice of the same buffer; V cannot return that borrow.
//
// This is slightly more efficient than using the formatting
// infrastructure as it avoids virtual calls, and may avoid
// double buffering.
//
// [`Uuid`]: ../struct.Uuid.html
//
// # Panics
//
// Panics if the buffer is not large enough: it must have length at least
// [`LENGTH`]. [`Uuid::encode_buffer`] can be used to get a
// sufficiently-large temporary buffer.
//
// [`LENGTH`]: #associatedconstant.LENGTH
// [`Uuid::encode_buffer`]: ../struct.Uuid.html#method.encode_buffer
//
// # Examples
//
// ```rust
// use uuid::Uuid;
//
// fn main() -> Result<(), uuid::Error> {
//     let uuid = Uuid::parse_str("936DA01f9abd4d9d80c702af85c822a8")?;
//
//     // the encoded portion is returned
//     assert_eq!(
//         uuid.simple().encode_lower(&mut Uuid::encode_buffer()),
//         "936da01f9abd4d9d80c702af85c822a8"
//     );
//
//     // the buffer is mutated directly, and trailing contents remains
//     let mut buf = [b'!'; 36];
//     assert_eq!(
//         uuid.simple().encode_lower(&mut buf),
//         "936da01f9abd4d9d80c702af85c822a8"
//     );
//     assert_eq!(
//         &buf as &[_],
//         b"936da01f9abd4d9d80c702af85c822a8!!!!" as &[_]
//     );
//
//     Ok(())
// }
// ```
// */
pub fn (value Simple) encode_lower(mut buffer []u8) string {
	return encode_simple(&value.value.bytes, mut buffer, false)
}

// Writes upper-case bytes into buffer, leaving its trailing contents unchanged.
// Panics if buffer has fewer than 32 bytes. The returned string owns its
// contents in V, adapting the source's mutable string-slice borrow.
// Writes the [`Uuid`] as an upper-case simple string to `buffer`,
// and returns an owned V string containing the encoded UUID.
// Rust returns a mutable subslice of the same buffer; V cannot return that borrow.
//
// [`Uuid`]: ../struct.Uuid.html
//
// # Panics
//
// Panics if the buffer is not large enough: it must have length at least
// [`LENGTH`]. [`Uuid::encode_buffer`] can be used to get a
// sufficiently-large temporary buffer.
//
// [`LENGTH`]: #associatedconstant.LENGTH
// [`Uuid::encode_buffer`]: ../struct.Uuid.html#method.encode_buffer
//
// # Examples
//
// ```rust
// use uuid::Uuid;
//
// fn main() -> Result<(), uuid::Error> {
//     let uuid = Uuid::parse_str("936da01f9abd4d9d80c702af85c822a8")?;
//
//     // the encoded portion is returned
//     assert_eq!(
//         uuid.simple().encode_upper(&mut Uuid::encode_buffer()),
//         "936DA01F9ABD4D9D80C702AF85C822A8"
//     );
//
//     // the buffer is mutated directly, and trailing contents remains
//     let mut buf = [b'!'; 36];
//     assert_eq!(
//         uuid.simple().encode_upper(&mut buf),
//         "936DA01F9ABD4D9D80C702AF85C822A8"
//     );
//     assert_eq!(
//         &buf as &[_],
//         b"936DA01F9ABD4D9D80C702AF85C822A8!!!!" as &[_]
//     );
//
//     Ok(())
// }
// ```
// */
pub fn (value Simple) encode_upper(mut buffer []u8) string {
	return encode_simple(&value.value.bytes, mut buffer, true)
}

// Get a reference to the underlying Uuid.
// Get a reference to the underlying [`Uuid`].
//
// # Examples
//
// ```rust
// use uuid::Uuid;
//
// let simple = Uuid::nil().simple();
// assert_eq!(*simple.as_uuid(), Uuid::nil());
// ```
pub fn (value &Simple) as_uuid() &Uuid { return &value.value }

// Consumes the formatter, returning the underlying Uuid.
// Consumes the [`Simple`], returning the underlying [`Uuid`].
//
// # Examples
//
// ```rust
// use uuid::Uuid;
//
// let simple = Uuid::nil().simple();
// assert_eq!(simple.into_uuid(), Uuid::nil());
// ```
pub fn (value Simple) into_uuid() Uuid { return value.value }

pub fn Simple.from_str(input &string) !Simple {
	parsed := parse_simple(string_view(input)) or {
		if err is InvalidUuid { return err.into_err() }
		return err
	}
	return Simple.from_uuid(Uuid.from_bytes(parsed))
}

// Expanded from src/fmt.rs::impl_fmt_traits / impl_fmt_from.
pub fn (value Simple) str() string { return value.lower_hex() }

pub fn (value Simple) lower_hex() string {
	mut buffer := []u8{len: simple_length}
	return value.encode_lower(mut buffer)
}

pub fn (value Simple) upper_hex() string {
	mut buffer := []u8{len: simple_length}
	return value.encode_upper(mut buffer)
}

pub fn (value Simple) display_fmt[F](mut formatter F) ! { value.lower_hex_fmt(mut formatter)! }

pub fn (value Simple) lower_hex_fmt[F](mut formatter F) ! {
	text := value.lower_hex()
	formatter.write_str(&text)!
}

pub fn (value Simple) upper_hex_fmt[F](mut formatter F) ! {
	text := value.upper_hex()
	formatter.write_str(&text)!
}

pub fn (value &Simple) as_ref() &Uuid { return &value.value }

pub fn (value &Simple) borrow() &Uuid { return &value.value }

pub fn (value Simple) clone() Simple { return value }

pub fn Simple.default() Simple { return Simple{} }

pub fn (value Simple) hash[H](mut state H) { value.value.hash(mut state) }

pub fn (left Simple) < (right Simple) bool {
	return left.value < right.value
}

// Get an owned Urn formatter. Both values have Rust Copy semantics.
// Get a [`Urn`] formatter.
pub fn (value Uuid) urn() Urn { return Urn{ value: value } }

// Get a borrowed Urn formatter. Both transparent layouts contain one Uuid.
// Get a borrowed [`Urn`] formatter.
pub fn (value &Uuid) as_urn() &Urn { return unsafe { &Urn(value) } }

// The length of a urn Uuid string.
pub const urn_length = 45

// Creates a Urn from a Uuid.
// Creates a [`Urn`] from a [`Uuid`].
//
// [`Uuid`]: ../struct.Uuid.html
// [`Urn`]: struct.Urn.html
pub fn Urn.from_uuid(value Uuid) Urn { return Urn{ value: value } }

// Writes lower-case bytes into buffer, leaving its trailing contents unchanged.
// Panics if buffer has fewer than 45 bytes. The returned string owns its
// contents in V, adapting the source's mutable string-slice borrow.
// Writes the [`Uuid`] as a lower-case URN string to
// `buffer`, and returns an owned V string containing the encoded UUID.
// Rust returns a mutable subslice of the same buffer; V cannot return that borrow.
//
// This is slightly more efficient than using the formatting
// infrastructure as it avoids virtual calls, and may avoid
// double buffering.
//
// [`Uuid`]: ../struct.Uuid.html
//
// # Panics
//
// Panics if the buffer is not large enough: it must have length at least
// [`LENGTH`]. [`Uuid::encode_buffer`] can be used to get a
// sufficiently-large temporary buffer.
//
// [`LENGTH`]: #associatedconstant.LENGTH
// [`Uuid::encode_buffer`]: ../struct.Uuid.html#method.encode_buffer
//
// # Examples
//
// ```rust
// use uuid::Uuid;
//
// fn main() -> Result<(), uuid::Error> {
//     let uuid = Uuid::parse_str("936DA01f9abd4d9d80c702af85c822a8")?;
//
//     // the encoded portion is returned
//     assert_eq!(
//         uuid.urn().encode_lower(&mut Uuid::encode_buffer()),
//         "urn:uuid:936da01f-9abd-4d9d-80c7-02af85c822a8"
//     );
//
//     // the buffer is mutated directly, and trailing contents remains
//     let mut buf = [b'!'; 49];
//     uuid.urn().encode_lower(&mut buf);
//     assert_eq!(
//         uuid.urn().encode_lower(&mut buf),
//         "urn:uuid:936da01f-9abd-4d9d-80c7-02af85c822a8"
//     );
//     assert_eq!(
//         &buf as &[_],
//         b"urn:uuid:936da01f-9abd-4d9d-80c7-02af85c822a8!!!!" as &[_]
//     );
//
//     Ok(())
// }
// ```
// */
pub fn (value Urn) encode_lower(mut buffer []u8) string {
	return encode_urn(&value.value.bytes, mut buffer, false)
}

// Writes upper-case bytes into buffer, leaving its trailing contents unchanged.
// Panics if buffer has fewer than 45 bytes. The returned string owns its
// contents in V, adapting the source's mutable string-slice borrow.
// Writes the [`Uuid`] as an upper-case URN string to
// `buffer`, and returns an owned V string containing the encoded UUID.
// Rust returns a mutable subslice of the same buffer; V cannot return that borrow.
//
// This is slightly more efficient than using the formatting
// infrastructure as it avoids virtual calls, and may avoid
// double buffering.
//
// [`Uuid`]: ../struct.Uuid.html
//
// # Panics
//
// Panics if the buffer is not large enough: it must have length at least
// [`LENGTH`]. [`Uuid::encode_buffer`] can be used to get a
// sufficiently-large temporary buffer.
//
// [`LENGTH`]: #associatedconstant.LENGTH
// [`Uuid::encode_buffer`]: ../struct.Uuid.html#method.encode_buffer
//
// # Examples
//
// ```rust
// use uuid::Uuid;
//
// fn main() -> Result<(), uuid::Error> {
//     let uuid = Uuid::parse_str("936da01f9abd4d9d80c702af85c822a8")?;
//
//     // the encoded portion is returned
//     assert_eq!(
//         uuid.urn().encode_upper(&mut Uuid::encode_buffer()),
//         "urn:uuid:936DA01F-9ABD-4D9D-80C7-02AF85C822A8"
//     );
//
//     // the buffer is mutated directly, and trailing contents remains
//     let mut buf = [b'!'; 49];
//     assert_eq!(
//         uuid.urn().encode_upper(&mut buf),
//         "urn:uuid:936DA01F-9ABD-4D9D-80C7-02AF85C822A8"
//     );
//     assert_eq!(
//         &buf as &[_],
//         b"urn:uuid:936DA01F-9ABD-4D9D-80C7-02AF85C822A8!!!!" as &[_]
//     );
//
//     Ok(())
// }
// ```
// */
pub fn (value Urn) encode_upper(mut buffer []u8) string {
	return encode_urn(&value.value.bytes, mut buffer, true)
}

// Get a reference to the underlying Uuid.
// Get a reference to the underlying [`Uuid`].
//
// # Examples
//
// ```rust
// use uuid::Uuid;
//
// let urn = Uuid::nil().urn();
// assert_eq!(*urn.as_uuid(), Uuid::nil());
// ```
pub fn (value &Urn) as_uuid() &Uuid { return &value.value }

// Consumes the formatter, returning the underlying Uuid.
// Consumes the [`Urn`], returning the underlying [`Uuid`].
//
// # Examples
//
// ```rust
// use uuid::Uuid;
//
// let urn = Uuid::nil().urn();
// assert_eq!(urn.into_uuid(), Uuid::nil());
// ```
pub fn (value Urn) into_uuid() Uuid { return value.value }

pub fn Urn.from_str(input &string) !Urn {
	parsed := parse_urn(string_view(input)) or {
		if err is InvalidUuid { return err.into_err() }
		return err
	}
	return Urn.from_uuid(Uuid.from_bytes(parsed))
}

// Expanded from src/fmt.rs::impl_fmt_traits / impl_fmt_from.
pub fn (value Urn) str() string { return value.lower_hex() }

pub fn (value Urn) lower_hex() string {
	mut buffer := []u8{len: urn_length}
	return value.encode_lower(mut buffer)
}

pub fn (value Urn) upper_hex() string {
	mut buffer := []u8{len: urn_length}
	return value.encode_upper(mut buffer)
}

pub fn (value Urn) display_fmt[F](mut formatter F) ! { value.lower_hex_fmt(mut formatter)! }

pub fn (value Urn) lower_hex_fmt[F](mut formatter F) ! {
	text := value.lower_hex()
	formatter.write_str(&text)!
}

pub fn (value Urn) upper_hex_fmt[F](mut formatter F) ! {
	text := value.upper_hex()
	formatter.write_str(&text)!
}

pub fn (value &Urn) as_ref() &Uuid { return &value.value }

pub fn (value &Urn) borrow() &Uuid { return &value.value }

pub fn (value Urn) clone() Urn { return value }

pub fn Urn.default() Urn { return Urn{} }

pub fn (value Urn) hash[H](mut state H) { value.value.hash(mut state) }

pub fn (left Urn) < (right Urn) bool {
	return left.value < right.value
}

// Get an owned Braced formatter. Both values have Rust Copy semantics.
// Get a [`Braced`] formatter.
pub fn (value Uuid) braced() Braced { return Braced{ value: value } }

// Get a borrowed Braced formatter. Both transparent layouts contain one Uuid.
// Get a borrowed [`Braced`] formatter.
pub fn (value &Uuid) as_braced() &Braced { return unsafe { &Braced(value) } }

// The length of a braced Uuid string.
pub const braced_length = 38

// Creates a Braced from a Uuid.
// Creates a [`Braced`] from a [`Uuid`].
//
// [`Uuid`]: ../struct.Uuid.html
// [`Braced`]: struct.Braced.html
pub fn Braced.from_uuid(value Uuid) Braced { return Braced{ value: value } }

// Writes lower-case bytes into buffer, leaving its trailing contents unchanged.
// Panics if buffer has fewer than 38 bytes. The returned string owns its
// contents in V, adapting the source's mutable string-slice borrow.
// Writes the [`Uuid`] as a lower-case hyphenated string surrounded by
// braces to `buffer`, and returns an owned V string containing the encoded UUID.
// Rust returns a mutable subslice of the same buffer; V cannot return that borrow.
//
// This is slightly more efficient than using the formatting
// infrastructure as it avoids virtual calls, and may avoid
// double buffering.
//
// [`Uuid`]: ../struct.Uuid.html
//
// # Panics
//
// Panics if the buffer is not large enough: it must have length at least
// [`LENGTH`]. [`Uuid::encode_buffer`] can be used to get a
// sufficiently-large temporary buffer.
//
// [`LENGTH`]: #associatedconstant.LENGTH
// [`Uuid::encode_buffer`]: ../struct.Uuid.html#method.encode_buffer
//
// # Examples
//
// ```rust
// use uuid::Uuid;
//
// fn main() -> Result<(), uuid::Error> {
//     let uuid = Uuid::parse_str("936DA01f9abd4d9d80c702af85c822a8")?;
//
//     // the encoded portion is returned
//     assert_eq!(
//         uuid.braced()
//             .encode_lower(&mut Uuid::encode_buffer()),
//         "{936da01f-9abd-4d9d-80c7-02af85c822a8}"
//     );
//
//     // the buffer is mutated directly, and trailing contents remains
//     let mut buf = [b'!'; 40];
//     uuid.braced().encode_lower(&mut buf);
//     assert_eq!(
//         &buf as &[_],
//         b"{936da01f-9abd-4d9d-80c7-02af85c822a8}!!" as &[_]
//     );
//
//     Ok(())
// }
// ```
// */
pub fn (value Braced) encode_lower(mut buffer []u8) string {
	return encode_braced(&value.value.bytes, mut buffer, false)
}

// Writes upper-case bytes into buffer, leaving its trailing contents unchanged.
// Panics if buffer has fewer than 38 bytes. The returned string owns its
// contents in V, adapting the source's mutable string-slice borrow.
// Writes the [`Uuid`] as an upper-case hyphenated string surrounded by
// braces to `buffer`, and returns an owned V string containing the encoded UUID.
// Rust returns a mutable subslice of the same buffer; V cannot return that borrow.
//
// This is slightly more efficient than using the formatting
// infrastructure as it avoids virtual calls, and may avoid
// double buffering.
//
// [`Uuid`]: ../struct.Uuid.html
//
// # Panics
//
// Panics if the buffer is not large enough: it must have length at least
// [`LENGTH`]. [`Uuid::encode_buffer`] can be used to get a
// sufficiently-large temporary buffer.
//
// [`LENGTH`]: #associatedconstant.LENGTH
// [`Uuid::encode_buffer`]: ../struct.Uuid.html#method.encode_buffer
//
// # Examples
//
// ```rust
// use uuid::Uuid;
//
// fn main() -> Result<(), uuid::Error> {
//     let uuid = Uuid::parse_str("936da01f9abd4d9d80c702af85c822a8")?;
//
//     // the encoded portion is returned
//     assert_eq!(
//         uuid.braced()
//             .encode_upper(&mut Uuid::encode_buffer()),
//         "{936DA01F-9ABD-4D9D-80C7-02AF85C822A8}"
//     );
//
//     // the buffer is mutated directly, and trailing contents remains
//     let mut buf = [b'!'; 40];
//     uuid.braced().encode_upper(&mut buf);
//     assert_eq!(
//         &buf as &[_],
//         b"{936DA01F-9ABD-4D9D-80C7-02AF85C822A8}!!" as &[_]
//     );
//
//     Ok(())
// }
// ```
// */
pub fn (value Braced) encode_upper(mut buffer []u8) string {
	return encode_braced(&value.value.bytes, mut buffer, true)
}

// Get a reference to the underlying Uuid.
// Get a reference to the underlying [`Uuid`].
//
// # Examples
//
// ```rust
// use uuid::Uuid;
//
// let braced = Uuid::nil().braced();
// assert_eq!(*braced.as_uuid(), Uuid::nil());
// ```
pub fn (value &Braced) as_uuid() &Uuid { return &value.value }

// Consumes the formatter, returning the underlying Uuid.
// Consumes the [`Braced`], returning the underlying [`Uuid`].
//
// # Examples
//
// ```rust
// use uuid::Uuid;
//
// let braced = Uuid::nil().braced();
// assert_eq!(braced.into_uuid(), Uuid::nil());
// ```
pub fn (value Braced) into_uuid() Uuid { return value.value }

pub fn Braced.from_str(input &string) !Braced {
	parsed := parse_braced(string_view(input)) or {
		if err is InvalidUuid { return err.into_err() }
		return err
	}
	return Braced.from_uuid(Uuid.from_bytes(parsed))
}

// Expanded from src/fmt.rs::impl_fmt_traits / impl_fmt_from.
pub fn (value Braced) str() string { return value.lower_hex() }

pub fn (value Braced) lower_hex() string {
	mut buffer := []u8{len: braced_length}
	return value.encode_lower(mut buffer)
}

pub fn (value Braced) upper_hex() string {
	mut buffer := []u8{len: braced_length}
	return value.encode_upper(mut buffer)
}

pub fn (value Braced) display_fmt[F](mut formatter F) ! { value.lower_hex_fmt(mut formatter)! }

pub fn (value Braced) lower_hex_fmt[F](mut formatter F) ! {
	text := value.lower_hex()
	formatter.write_str(&text)!
}

pub fn (value Braced) upper_hex_fmt[F](mut formatter F) ! {
	text := value.upper_hex()
	formatter.write_str(&text)!
}

pub fn (value &Braced) as_ref() &Uuid { return &value.value }

pub fn (value &Braced) borrow() &Uuid { return &value.value }

pub fn (value Braced) clone() Braced { return value }

pub fn Braced.default() Braced { return Braced{} }

pub fn (value Braced) hash[H](mut state H) { value.value.hash(mut state) }

pub fn (left Braced) < (right Braced) bool {
	return left.value < right.value
}

// The source enum derives Debug. Variant's Debug names equal its Display names.
pub fn (value Version) str() string {
	return match value {
		.nil { 'Nil' }
		.mac { 'Mac' }
		.dce { 'Dce' }
		.md5 { 'Md5' }
		.random { 'Random' }
		.sha1 { 'Sha1' }
		.sort_mac { 'SortMac' }
		.sort_rand { 'SortRand' }
		.custom { 'Custom' }
		.max { 'Max' }
	}
}

pub fn (value Version) debug_fmt[F](mut formatter F) ! {
	text := value.str()
	formatter.write_str(&text)!
}

pub fn (value Variant) debug_fmt[F](mut formatter F) ! {
	text := value.str()
	formatter.write_str(&text)!
}

pub fn (value Variant) display_fmt[F](mut formatter F) ! {
	text := value.str()
	formatter.write_str(&text)!
}

// The formatter's Debug derive is a tuple containing its Uuid field.
pub fn (value Hyphenated) debug_fmt[F](mut formatter F) ! {
	name := 'Hyphenated'
	formatter.debug_tuple_field1_finish(&name, value.value)!
}

pub fn (value Hyphenated) cmp(other Hyphenated) int { return value.value.cmp(other.value) }

pub fn (value Hyphenated) partial_cmp(other Hyphenated) ?int { return value.cmp(other) }

// The formatter's Debug derive is a tuple containing its Uuid field.
pub fn (value Simple) debug_fmt[F](mut formatter F) ! {
	name := 'Simple'
	formatter.debug_tuple_field1_finish(&name, value.value)!
}

pub fn (value Simple) cmp(other Simple) int { return value.value.cmp(other.value) }

pub fn (value Simple) partial_cmp(other Simple) ?int { return value.cmp(other) }

// The formatter's Debug derive is a tuple containing its Uuid field.
pub fn (value Urn) debug_fmt[F](mut formatter F) ! {
	name := 'Urn'
	formatter.debug_tuple_field1_finish(&name, value.value)!
}

pub fn (value Urn) cmp(other Urn) int { return value.value.cmp(other.value) }

pub fn (value Urn) partial_cmp(other Urn) ?int { return value.cmp(other) }

// The formatter's Debug derive is a tuple containing its Uuid field.
pub fn (value Braced) debug_fmt[F](mut formatter F) ! {
	name := 'Braced'
	formatter.debug_tuple_field1_finish(&name, value.value)!
}

pub fn (value Braced) cmp(other Braced) int { return value.value.cmp(other.value) }

pub fn (value Braced) partial_cmp(other Braced) ?int { return value.cmp(other) }
