module bytes

import sync.stdatomic

// STUB: bytes::Bytes uses immutable shared storage; this minimal owner implements
// the construction, borrowing, equality and cheap Clone surface used by requests.
@[heap]
struct SharedBytes {
mut:
	references u64 = 1
	data       []u8
}

// STUB: V's ownership destructor contract releases the source's reference count.
interface Drop {
mut:
	drop()
}

// STUB: bytes::Bytes owns one reference to an immutable byte allocation. Ordinary
// V builds collect the shared allocation; ownership builds release it at scope exit.
pub struct Bytes implements Drop {
mut:
	inner &SharedBytes = unsafe { nil }
}

// STUB: Bytes::new/Default share an allocation-free empty byte slice.
const empty_bytes = []u8{}

// STUB: Bytes::from(Vec<u8>) transfers the encoded allocation without copying it.
pub fn Bytes.from(data []u8) Bytes {
	return Bytes{ inner: &SharedBytes{ data: data } }
}

// STUB: Bytes::from_static accepts the source's static slice. V has no static
// slice lifetime, so this boundary owns a copy before any request can retain it.
pub fn Bytes.from_static(data &[]u8) Bytes {
	return Bytes.from(data.clone())
}

// STUB: the observed Into<Bytes> implementations consume a Bytes, Vec<u8>, or
// String. V's string-to-byte-array conversion needs a separate owned descriptor.
pub fn into[T](value T) Bytes {
	$if T is Bytes {
		return value
	} $else $if T is []u8 {
		return Bytes.from(value)
	} $else $if T is string {
		return Bytes.from(value.bytes())
	} $else {
		$compile_error('Into<Bytes> requires Bytes, []u8, or string')
	}
}

// STUB: Bytes::clone increments an atomic reference count and shares its bytes.
pub fn (value &Bytes) clone() Bytes {
	if value.inner == unsafe { nil } {
		return Bytes{}
	}
	_ = stdatomic.fetch_add_u64(&value.inner.references, 1)
	return Bytes{ inner: value.inner }
}

// STUB: Bytes::Deref/AsRef<[u8]> borrows the immutable allocation.
pub fn (value &Bytes) as_bytes() &[]u8 {
	if value.inner == unsafe { nil } {
		return &empty_bytes
	}
	return &value.inner.data
}

// STUB: Bytes::len observes the shared allocation without taking ownership.
pub fn (value &Bytes) len() int {
	return value.as_bytes().len
}

// STUB: Bytes's content equality is independent of its shared allocation identity.
pub fn (left &Bytes) == (right &Bytes) bool {
	return *left.as_bytes() == *right.as_bytes()
}

// STUB: bytes::Bytes Drop releases the allocation only after the last owner.
pub fn (mut value Bytes) drop() {
	if value.inner == unsafe { nil } {
		return
	}
	if stdatomic.fetch_sub_u64(&value.inner.references, 1) == 1 {
		mut inner := unsafe { value.inner }
		$if ownership ? {
			drop_owned(inner.data)
		} $else {
			unsafe { inner.data.free() }
		}
		unsafe { free(inner) }
	}
	value.inner = unsafe { nil }
}
