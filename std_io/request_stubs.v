module std_io

// STUB: std::io::Cursor<&[u8]> retains a borrowed byte slice for zstd's stream
// helpers. V disallows &[]u8 struct fields, so the synchronous borrow retains
// its pointer and length. Other Cursor payloads and Read APIs are not needed.
pub struct Cursor {
pub:
	data voidptr
	len  int
}

// STUB: Cursor::new consumes the allocation-free borrowed slice descriptor.
pub fn Cursor.new(bytes &[]u8) Cursor {
	return Cursor{ data: bytes.data, len: bytes.len }
}
