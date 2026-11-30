module std_iter

// Selected source surface: Rust 1.95.0 library/alloc/src/vec/{mod.rs,into_iter.rs}
// at 59807616e1fa2540724bfbac14d7976d7e4a3860: Vec::into_iter, IntoIter::next,
// as_slice, and destruction of the remaining owned range. Copyright The Rust
// Project Contributors; MIT license in LICENSE-RUST-MIT. Other IntoIter methods,
// allocator parameters, specialization, and panic unwinding are separate work.

// An iterator that moves out of a vector.
//
// This struct is created by the into_iter method on the owned-array wrapper
// (the V representation of Vec's IntoIterator trait).
//
// Example:
//     v := [0, 1, 2]
//     iter := owned_array(v).into_iter()
//
// The native array descriptor represents Rust's allocation base/capacity and
// current pointer/end: pop_left advances data and records the original base in
// offset, while len is the remaining element count. For V's empty element types
// len still tracks exhaustion without using a potentially unaligned end pointer.
//
// IntoIter::drop destroys the remaining elements, then RawVec deallocates the
// original allocation. V's generated ownership destruction does exactly that for
// this owned array field, including its offset; yielded elements are outside its
// live range. Ordinary V GC builds collect allocations rather than providing
// Rust's deterministic lexical Drop. They do not promise custom Drop timing.
pub struct ArrayIntoIter[T] {
mut:
	items []T
}

// Rust advances its current pointer before reading the element. V's pop_left
// has the same transfer boundary: it advances the live range and reads the old
// first element without cloning it. The pointer stays aligned according to V's
// native element layout; no reversal or relocation of remaining items is needed.
pub fn (mut iter ArrayIntoIter[T]) next[T]() ?T {
	if iter.items.len == 0 { return none }
	return iter.items.pop_left()
}

// Returns the remaining items of this iterator as a slice.
//
// Example:
//     mut iter := owned_array([`a`, `b`, `c`]).into_iter()
//     assert *iter.as_slice() == [`a`, `b`, `c`]
//     _ = iter.next() or { panic('missing a') }
//     assert *iter.as_slice() == [`b`, `c`]
//
// This view borrows the iterator; it must not outlive it or a subsequent mutable
// borrow, matching the source slice lifetime.
pub fn (iter &ArrayIntoIter[T]) as_slice[T]() &[]T {
	return &iter.items
}

// V arrays cannot receive external generic methods. This wrapper supplies Vec's
// IntoIterator boundary and owns the same array allocation without copying items.
pub struct IntoArray[T] {
	items []T
}

pub fn owned_array[T](items []T) IntoArray[T] {
	return IntoArray[T]{ items: items }
}

// Creates a consuming iterator, that is, one that moves each value out of
// the vector (from start to end). The vector cannot be used after calling this.
//
// Example:
//     v := ['a'.clone(), 'b'.clone()]
//     mut iter := owned_array(v).into_iter()
//     first_element := iter.next()
//     assert first_element == ?string('a')
//     assert iter.next() == ?string('b')
//     assert iter.next() == none
//
// Rust's ManuallyDrop prevents the consumed Vec and allocator from being
// destroyed during this transfer. Moving the array field supplies that same
// boundary under V ownership, without a second allocation or an element clone.
pub fn (items IntoArray[T]) into_iter[T]() ArrayIntoIter[T] {
	return ArrayIntoIter[T]{ items: items.items }
}
