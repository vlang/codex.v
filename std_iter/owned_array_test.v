module std_iter

fn owned_string(value string) string {
	$if ownership ? {
		return value.to_owned()
	}
	return value.clone()
}

// Rust alloc/src/vec/mod.rs::IntoIterator::into_iter's original doc example.
fn test_into_iter_doc_example() {
	v := [owned_string('a'), owned_string('b')]
	mut iter := owned_array(v).into_iter()
	first_element := iter.next()
	assert first_element == ?string('a')
	assert iter.next() == ?string('b')
	assert iter.next() == none
}

// Rust library/alloctests/tests/vec.rs::test_into_iter_as_slice. The source
// setup, each next call, and all three assertions are retained.
fn test_into_iter_as_slice() {
	vec := [`a`, `b`, `c`]
	mut into_iter := owned_array(vec).into_iter()
	assert *into_iter.as_slice() == [`a`, `b`, `c`]
	_ = into_iter.next() or { panic('missing a') }
	assert *into_iter.as_slice() == [`b`, `c`]
	_ = into_iter.next() or { panic('missing b') }
	_ = into_iter.next() or { panic('missing c') }
	assert *into_iter.as_slice() == []rune{}
}

fn test_move_boundaries_retain_allocation_and_string_storage() {
	values := [owned_string('first'), owned_string('second'), owned_string('third')]
	base := uint(values.data)
	first_pointer := uint(values[0].str)
	second_pointer := uint(values[1].str)
	mut iter := owned_array(values).into_iter()
	assert uint(iter.items.data) == base
	first := iter.next() or { panic('missing first') }
	assert first == 'first'
	assert uint(first.str) == first_pointer
	assert uint(iter.items.data) == base + uint(sizeof(string))
	assert iter.items.offset == int(sizeof(string))
	second := iter.next() or { panic('missing second') }
	assert second == 'second'
	assert uint(second.str) == second_pointer
	assert uint(iter.items.data) == base + uint(2 * sizeof(string))
	assert iter.items.offset == int(2 * sizeof(string))
	assert *iter.as_slice() == ['third']
	assert first == 'first'
	assert second == 'second'
}

struct EmptyElement {}

fn test_empty_and_empty_element_iteration_remain_exhausted() {
	mut empty := owned_array([]string{}).into_iter()
	for _ in 0 .. 3 {
		assert empty.next() == none
	}
	mut iter := owned_array([EmptyElement{}, EmptyElement{}, EmptyElement{}]).into_iter()
	for _ in 0 .. 3 {
		assert iter.next() != none
	}
	for _ in 0 .. 3 {
		assert iter.next() == none
	}
	assert (*iter.as_slice()).len == 0
}

// Remaining-array destruction is the V mapping of IntoIter::Drop. These
// observations require the ownership build; ordinary GC has no lexical Drop.
interface Drop {
mut:
	drop()
}

@[heap]
struct DropTrace {
mut:
	count int
	order [8]int
}

struct TrackedElement implements Drop {
	id    int
	trace &DropTrace
}

fn (mut value TrackedElement) drop() {
	// The trace is a test-owned value that outlives every tracked element.
	unsafe {
		value.trace.order[value.trace.count] = value.id
		value.trace.count++
	}
}

fn take_first_leaving_remaining_owned(trace &DropTrace) TrackedElement {
	mut iter := owned_array([
		TrackedElement{ id: 1, trace: trace },
		TrackedElement{ id: 2, trace: trace },
		TrackedElement{ id: 3, trace: trace },
	]).into_iter()
	first := iter.next() or { panic('missing first') }
	return first
}

fn leave_all_owned(trace &DropTrace) {
	iter := owned_array([
		TrackedElement{ id: 4, trace: trace },
		TrackedElement{ id: 5, trace: trace },
	]).into_iter()
	assert (*iter.as_slice()).len == 2
}

fn test_ownership_drop_destroys_only_remaining_items_in_source_order() {
	$if ownership ? {
		mut trace := DropTrace{}
		first := take_first_leaving_remaining_owned(&trace)
		assert first.id == 1
		assert trace.count == 2
		assert trace.order[..2] == [2, 3]
		drop_owned(first)
		assert trace.count == 3
		assert trace.order[..3] == [2, 3, 1]
		leave_all_owned(&trace)
		assert trace.count == 5
		assert trace.order[..5] == [2, 3, 1, 4, 5]
	}
}
