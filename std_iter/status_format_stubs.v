module std_iter

// STUB: shared item from std::slice::Iter<T>. V's optional generic reference
// representation is unreliable, so a typed wrapper carries the non-owning item.
pub struct SliceItem[T] {
	value &T
}

// STUB: AsRef<str> on a borrowed slice item, preserving the original item's
// string reference rather than allocating an owned string.
pub fn (item &SliceItem[T]) as_ref[T]() &string {
	$if T is string {
		return item.value
	} $else $if T is &string {
		return *item.value
	} $else {
		return item.value.as_ref()
	}
}

// STUB: std::slice::Iter<T>, whose items are shared references into its owner.
// V rejects reference-to-array fields, so the iterator owns an array of views;
// allocating the views does not copy or consume the original items.
pub struct SliceIter[T] {
	items []SliceItem[T]
mut:
	index int
}

// STUB: std::slice::Iter<T>::next. The returned reference remains owned by the
// original slice, which must outlive the iterator as in Rust.
pub fn (mut iter SliceIter[T]) next[T]() ?SliceItem[T] {
	if iter.index >= iter.items.len {
		return none
	}
	index := iter.index
	iter.index++
	return iter.items[index]
}

// STUB: &[T]'s IntoIterator boundary, borrowing the original V array.
pub struct IntoSlice[T] {
	items []SliceItem[T]
}

// STUB: Wrap a borrowed V array for Rust &[T]::into_iter without cloning it.
pub fn borrowed_slice[T](items &[]T) IntoSlice[T] {
	mut views := []SliceItem[T]{cap: items.len}
	for index in 0 .. items.len {
		views << SliceItem[T]{ value: &items[index] }
	}
	return IntoSlice[T]{ items: views }
}

// STUB: &[T]::into_iter, consuming the view and preserving its shared owner.
pub fn (items IntoSlice[T]) into_iter[T]() SliceIter[T] {
	return SliceIter[T]{ items: items.items }
}
