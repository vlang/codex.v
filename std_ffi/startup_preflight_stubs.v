module std_ffi

import encoding.utf8

// Selected Rust 1.95 std/ffi/os_str.rs and sys/os_str/{bytes,wtf8}.rs operations
// at 59807616e1fa2540724bfbac14d7976d7e4a3860. The owned V string stores arbitrary
// Unix bytes or the Windows WTF-8 encoding, including unpaired UTF-16 surrogates.
// It is a byte owner, not an assertion that native strings are Unicode strings.
pub struct OsString {
pub:
	bytes string
}

// OsString::from(String) consumes its storage without copying.
pub fn OsString.from(bytes string) OsString {
	return OsString{ bytes: bytes }
}

// Unix OsStringExt::from_vec consumes arbitrary native bytes. V's array-to-string
// boundary copies the byte vector because its string and array owners differ.
pub fn OsString.from_vec(bytes []u8) OsString {
	return OsString{ bytes: bytes.bytestr() }
}

// Safe Copy view of Option<&str>; avoids V's unsupported &?string / ?&string.
pub struct BorrowedUtf8 {
pub:
	present bool
	value   &string = unsafe { nil }
}

// Converts an OsStr to a string slice. Native bytes that are not valid Unicode
// produce None; the successful result borrows the same owner.
pub fn (value &OsString) to_str() BorrowedUtf8 {
	return BorrowedUtf8{ present: utf8.validate(value.bytes.str, value.bytes.len), value: &value.bytes }
}

// OsString::clone / OsStr::to_os_string copy the native buffer.
pub fn (value &OsString) clone() OsString {
	return OsString{ bytes: value.bytes.clone() }
}

pub fn (value &OsString) to_os_string() OsString {
	return value.clone()
}

pub fn (value &OsString) as_os_str() &OsString {
	return value
}

pub fn (value &OsString) equals(other &OsString) bool {
	return value.bytes == other.bytes
}

// V Result errors must implement IError. This wrapper preserves the original
// OsString that Rust returns in Err instead of replacing it with a diagnostic.
pub struct IntoStringError {
pub:
	value OsString
}

pub fn (err &IntoStringError) msg() string {
	return err.value.debug()
}

pub fn (err &IntoStringError) code() int {
	return 0
}

// Consumes the native string and tries to convert it to Unicode. Success moves
// the same buffer; failure retains the original native string in the error.
pub fn (value OsString) into_string() !string {
	if !utf8.validate(value.bytes.str, value.bytes.len) {
		return IntoStringError{ value: value }
	}
	return value.bytes
}
