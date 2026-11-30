module std_io

import std_fmt

// Selected Error representation from Rust 1.95 std/io/error.rs at
// 59807616e1fa2540724bfbac14d7976d7e4a3860: native codes and owned string payloads.
// Arbitrary boxed error payloads and Error's downcast APIs are separate surfaces.
// V's borrowed msg() must return an owned string because V lacks borrowed &str.
pub struct Error {
	error_kind     ErrorKind
	message        string
	os_code        int
	native         bool
	raw_native     bool
	simple         bool
	static_message bool
}

// Error::new's String payload specialization consumes the supplied message.
pub fn Error.new(kind ErrorKind, message string) Error {
	return Error{ error_kind: kind, message: message }
}

// Compatibility constructor for existing external adapters that already captured
// the native message and kind. New native dependencies use from_raw_os_error.
pub fn Error.from_native(kind ErrorKind, os_code int, message string) Error {
	return Error{ error_kind: kind, message: message, os_code: os_code, native: true }
}

// Creates an error from an OS code. Rust resolves its kind and message lazily.
pub fn Error.from_raw_os_error(code int) Error {
	return Error{ os_code: code, native: true, raw_native: true }
}

// From<ErrorKind> uses the source's allocation-free simple representation.
pub fn Error.from_kind(kind ErrorKind) Error {
	return Error{ error_kind: kind, simple: true }
}

// const_error!/Error::from_static_message. Source callers supply literals;
// V stores those immutable literal bytes without allocating a boxed payload.
pub fn Error.from_static_message(kind ErrorKind, message string) Error {
	return Error{ error_kind: kind, message: message, static_message: true }
}

// Returns the native error code, including Some(0), or None for custom errors.
pub fn (err &Error) raw_os_error() ?int {
	if err.native { return err.os_code }
	return none
}

// Error::kind.
pub fn (err &Error) kind() ErrorKind {
	if err.raw_native { return native_error_kind(err.os_code) }
	return err.error_kind
}

// Error's Display adapter returns an owned V string from the borrowed error.
pub fn (err &Error) msg() string {
	if err.simple { return err.error_kind.str() }
	if err.raw_native {
		detail := native_error_string(err.os_code)
		return '${detail} (os error ${err.os_code})'
	}
	if err.native {
		return '${err.message} (os error ${err.os_code})'
	}
	return err.message.clone()
}

// IError's required numeric accessor; use raw_os_error to distinguish None/zero.
pub fn (err &Error) code() int {
	return err.os_code
}

// Repr::Debug for the selected native, simple, and owned String payloads.
pub fn (err &Error) debug() string {
	kind := err.kind().debug_name()
	if err.native {
		detail := if err.raw_native {
			native_error_string(err.os_code)
		} else {
			err.message.clone()
		}
		return 'Os { code: ${err.os_code}, kind: ${kind}, message: ${std_fmt.debug_string(&detail)} }'
	}
	if err.simple { return 'Kind(${kind})' }
	if err.static_message {
		return 'Error { kind: ${kind}, message: ${std_fmt.debug_string(&err.message)} }'
	}
	return 'Custom { kind: ${kind}, error: ${std_fmt.debug_string(&err.message)} }'
}
