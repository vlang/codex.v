module serde_json

// Mapping checks for serde_json 1.0.149 src/value/{mod,index}.rs, src/map.rs,
// and src/number.rs at 4f6dbfac79647d032b0997b5ab73022340c6dab7. They exercise
// the source shared/mutable borrows, explicit Clone, consuming enum matches,
// and owning iterators with arbitrary_precision and preserve_order enabled.
fn owned_value_test_text(text &string) string {
	$if ownership ? {
		return text.to_owned()
	}
	return text.clone()
}

fn test_value_borrowed_lookups_keep_owner_and_payload_allocations() ! {
	literal := '{"label":"owned text","enabled":true,"items":["first",false],"nil":null}'
	text := owned_value_test_text(&literal)
	owner := from_str(&text)!
	label := 'label'
	enabled := 'enabled'
	items := 'items'
	nil_key := 'nil'
	absent := 'absent'
	root_children := owner.children.data
	root_keys := owner.keys.data
	label_address := uint(owner.children[0].text.str)
	first_address := uint(owner.children[2].children[0].text.str)
	for _ in 0 .. 3 {
		entry := owner.get(&label)
		assert entry.has_value
		assert voidptr(entry.value) == voidptr(owner.index(&label))
		borrowed_text := entry.value.as_str()
		assert borrowed_text.has_value
		assert *borrowed_text.value == 'owned text'
		assert uint(borrowed_text.value.str) == label_address
		object := owner.as_object()
		assert object.has_value
		assert object.len() == 4
		assert *object.key(0) == 'label'
		assert object.key(0).str == owner.keys[0].str
		assert object.get(&label).value == entry.value
		assert object.get(&enabled).value.as_bool() == ?bool(true)
		array := owner.index(&items)
		first := array.get_index(0)
		assert first.has_value
		first_text := first.value.as_str()
		assert first_text.has_value
		assert *first_text.value == 'first'
		assert uint(first_text.value.str) == first_address
		assert array.get_index(1).value.as_bool() == ?bool(false)
		assert !array.get_index(-1).has_value
		assert !array.get_index(2).has_value
		assert !owner.get_index(0).has_value
		assert !owner.get(&absent).has_value
		assert owner.index(&absent).is_null()
		assert owner.get(&nil_key).has_value
		assert owner.index(&nil_key).is_null()
		assert !entry.value.as_object().has_value
		assert entry.value.as_bool() == none
		assert !owner.as_str().has_value
		assert owner.children.data == root_children
		assert owner.keys.data == root_keys
		assert owner.to_string() == literal
	}
	assert owner.to_string() == literal
	assert text == literal
}

fn assert_value_clone_has_independent_allocations(original &Value, copied &Value) {
	assert original.equals(copied)
	if original.text.len > 0 {
		assert original.text.str != copied.text.str
	}
	if original.children.len > 0 {
		assert original.children.data != copied.children.data
	}
	if original.keys.len > 0 {
		assert original.keys.data != copied.keys.data
	}
	for index in 0 .. original.keys.len {
		assert original.keys[index] == copied.keys[index]
		assert original.keys[index].str != copied.keys[index].str
	}
	for index in 0 .. original.children.len {
		assert_value_clone_has_independent_allocations(&original.children[index], &copied.children[index])
	}
}

fn test_value_clone_is_recursive_and_mutable_borrows_change_only_copy() ! {
	literal := '{"items":["one",{"inner":["deep"]}],"meta":{"z":"before","flag":true}}'
	text := owned_value_test_text(&literal)
	original := from_str(&text)!
	mut copied := original.clone()
	assert_value_clone_has_independent_allocations(&original, &copied)
	items := 'items'
	meta := 'meta'
	{
		mut selected := copied.index_mut(&items)
		mut array := selected.as_array_mut()
		assert array.has_value
		added := 'two'
		array.push(Value.string(owned_value_test_text(&added)))
	}
	{
		mut selected := copied.index_mut(&meta)
		mut object := selected.as_object_mut()
		assert object.has_value
		before := 'after'
		added := 'new'
		object.extend({
			'z':     Value.string(owned_value_test_text(&before))
			'added': Value.string(owned_value_test_text(&added))
		})
	}
	assert original.to_string() == literal
	assert copied.to_string() == '{"items":["one",{"inner":["deep"]},"two"],"meta":{"z":"after","flag":true,"added":"new"}}'
	assert !original.equals(&copied)
	assert text == literal
}

// Rust assigns through &mut Value. A mut parameter expresses that safe borrow
// in V without a raw-pointer dereference in the test.
fn replace_value_test_slot(mut slot Value, replacement Value) {
	slot = replacement
}

fn test_null_mutable_index_inserts_and_replaces_existing_value_in_place() {
	mut owner := Value{}
	first := 'first'
	second := 'second'
	{
		mut entry := owner.index_mut(&first)
		assert entry.is_null()
		text := 'one'
		replace_value_test_slot(mut entry, Value.string(owned_value_test_text(&text)))
	}
	{
		mut entry := owner.index_mut(&second)
		assert entry.is_null()
		replace_value_test_slot(mut entry, Value.boolean(false))
	}
	assert owner.object_keys() or { panic('object') } == ['first', 'second']
	entry_address := voidptr(owner.index(&first))
	key_address := uint(owner.keys[0].str)
	children_address := owner.children.data
	{
		mut entry := owner.index_mut(&first)
		assert voidptr(entry) == entry_address
		text := 'replacement'
		replace_value_test_slot(mut entry, Value.string(owned_value_test_text(&text)))
	}
	assert owner.children.data == children_address
	assert uint(owner.keys[0].str) == key_address
	assert owner.object_keys() or { panic('object') } == ['first', 'second']
	assert owner.to_string() == '{"first":"replacement","second":false}'
}

fn test_consuming_string_variant_moves_original_payload() {
	literal := 'owned string payload'
	text := owned_value_test_text(&literal)
	address := uint(text.str)
	value := Value.string(text)
	assert uint(value.text.str) == address
	variant := value.into_variant()
	match variant {
		string {
			assert variant == literal
			assert uint(variant.str) == address
		}
		else {
			assert false, 'expected String'
		}
	}
}

fn test_consuming_array_variant_and_iterator_move_payloads_in_order() {
	first_literal := 'first owned array item'
	second_literal := 'second owned array item'
	first_text := owned_value_test_text(&first_literal)
	second_text := owned_value_test_text(&second_literal)
	first_address := uint(first_text.str)
	second_address := uint(second_text.str)
	values := [Value.string(first_text), Value.string(second_text)]
	array_address := values.data
	value := Value.array_value(values)
	assert value.children.data == array_address
	variant := value.into_variant()
	match variant {
		Array {
			assert variant.values.data == array_address
			mut iterator := variant.into_iter()
			assert iterator.as_slice().data == array_address
			assert iterator.as_slice().len == 2
			first := iterator.next() or { panic('first item') }
			assert first.text == first_literal
			assert uint(first.text.str) == first_address
			assert iterator.as_slice().len == 1
			second := iterator.next() or { panic('second item') }
			assert second.text == second_literal
			assert uint(second.text.str) == second_address
			assert iterator.next() == none
			assert iterator.next() == none
			assert first.text == first_literal
			assert second.text == second_literal
		}
		else {
			assert false, 'expected Array'
		}
	}
}

fn test_consuming_map_variant_and_iterator_move_keys_and_values_in_order() ! {
	literal := '{"second":"two","first":["one"]}'
	text := owned_value_test_text(&literal)
	value := from_str(&text)!
	keys_address := value.keys.data
	values_address := value.children.data
	first_key_address := uint(value.keys[0].str)
	second_key_address := uint(value.keys[1].str)
	first_text_address := uint(value.children[0].text.str)
	second_array_address := value.children[1].children.data
	second_text_address := uint(value.children[1].children[0].text.str)
	variant := value.into_variant()
	match variant {
		Map {
			assert variant.keys.data == keys_address
			assert variant.values.data == values_address
			mut iterator := variant.into_iter()
			assert iterator.keys.data == keys_address
			assert iterator.values.data == values_address
			first := iterator.next() or { panic('first entry') }
			assert first.key == 'second'
			assert uint(first.key.str) == first_key_address
			assert first.value.text == 'two'
			assert uint(first.value.text.str) == first_text_address
			second := iterator.next() or { panic('second entry') }
			assert second.key == 'first'
			assert uint(second.key.str) == second_key_address
			assert second.value.children.data == second_array_address
			assert second.value.children[0].text == 'one'
			assert uint(second.value.children[0].text.str) == second_text_address
			assert iterator.next() == none
			assert iterator.next() == none
			assert first.value.text == 'two'
			assert second.value.children[0].text == 'one'
		}
		else {
			assert false, 'expected Object'
		}
	}
	assert text == literal
}

// The source derives Hash for its String payload. This trace records that
// existing caller-owned String-hash boundary without choosing a hash algorithm.
struct NumberStringHashTrace {
mut:
	strings   []string
	addresses []uint
}

fn (mut trace NumberStringHashTrace) write_string(text &string) {
	trace.strings << text.clone()
	trace.addresses << uint(text.str)
}

fn test_number_clone_equality_hash_and_consumption_keep_string_boundaries() {
	literal := '1.25e+2'
	text := owned_value_test_text(&literal)
	address := uint(text.str)
	number := Number.from_string_unchecked(text)
	assert uint(number.n.str) == address
	copied := number.clone()
	assert number == copied
	assert uint(copied.n.str) != address
	different := Number.from_string_unchecked('1.25e2')
	assert number != different
	assert number.as_f64() == different.as_f64()
	mut trace := NumberStringHashTrace{}
	number.hash(mut trace)
	number.hash(mut trace)
	copied.hash(mut trace)
	assert trace.strings == [literal, literal, literal]
	assert trace.addresses == [address, address, uint(copied.n.str)]
	displayed := number.to_string()
	assert displayed == literal
	assert uint(displayed.str) != address
	assert number.n == literal
	value := Value.from_number(number)
	assert uint(value.text.str) == address
	variant := value.into_variant()
	match variant {
		Number {
			assert variant.n == literal
			assert uint(variant.n.str) == address
			assert variant == copied
		}
		else {
			assert false, 'expected Number'
		}
	}
}
