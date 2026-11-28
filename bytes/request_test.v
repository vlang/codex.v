module bytes

fn test_clones_share_the_allocation_until_the_last_owner_is_released() {
	mut original := Bytes.from([u8(0), 128, 255])
	copy := original.clone()
	assert original.as_bytes().data == copy.as_bytes().data
	original.drop()
	assert *copy.as_bytes() == [u8(0), 128, 255]
	original.drop()
	assert copy.len() == 3
}

fn test_byte_equality_is_content_based_and_default_is_empty() {
	left := Bytes.from([u8(1), 2, 3])
	right := Bytes.from([u8(1), 2, 3])
	different := Bytes.from([u8(1), 2, 4])
	assert left == right
	assert left != different
	assert left.as_bytes().data != right.as_bytes().data
	empty := Bytes{}
	empty_clone := empty.clone()
	assert empty == empty_clone
	assert empty.len() == 0
}

fn test_static_slice_conversion_keeps_its_owned_input_reusable() {
	mut owner := 'owned byte input'
	$if ownership ? {
		owner = owner.to_owned()
	}
	data := owner.bytes()
	first := Bytes.from_static(&data)
	second := Bytes.from_static(&data)
	assert first == second
	assert *first.as_bytes() == data
	assert owner == 'owned byte input'
	text := owner.clone()
	converted := into(text)
	assert converted == first
}
