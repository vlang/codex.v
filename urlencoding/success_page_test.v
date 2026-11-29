module urlencoding

// Encoder assertions from pinned urlencoding 2.1.3 src/lib.rs. Decode and the
// unrelated Encoded wrapper are outside this selected dependency translation.
fn test_it_encodes_successfully() {
	expected := 'this%20that'
	input := 'this that'
	result := encode(&input)
	assert expected == *result.as_str()
}

fn test_it_encodes_successfully_emoji() {
	emoji_string := '👾 Exterminate!'
	expected := '%F0%9F%91%BE%20Exterminate%21'
	result := encode(&emoji_string)
	assert expected == *result.as_str()
}

fn test_misc_encoder_assertions() {
	inputs := ['pureascii', '', '&a%b!c.d?e', '\x00', '\x00x', 'x\x00', 'x\x00x', 'aa\x00\x00bb']
	expected := ['pureascii', '', '%26a%25b%21c.d%3Fe', '%00', '%00x', 'x%00', 'x%00x', 'aa%00%00bb']
	for index in 0 .. inputs.len {
		result := encode(&inputs[index])
		assert *result.as_str() == expected[index]
	}
}

fn test_whatwg_encoder_examples() {
	inputs := ['≡', '‽', 'Say what‽']
	expected := ['%E2%89%A1', '%E2%80%BD', 'Say%20what%E2%80%BD']
	for index in 0 .. inputs.len {
		result := encode(&inputs[index])
		assert *result.as_str() == expected[index]
	}
}

fn test_encoder_cow_keeps_borrowed_owner_and_moves_owned_result() {
	mut input := 'hello'.clone()
	mut escaped := 'hello world'.clone()
	$if ownership ? {
		input = input.to_owned()
		escaped = escaped.to_owned()
	}
	for _ in 0 .. 2 {
		result := encode(&input)
		assert result.is_borrowed
		assert result.borrowed == &input
		assert *result.as_str() == 'hello'
		assert result.into_owned() == 'hello'
		encoded := encode(&escaped)
		assert !encoded.is_borrowed
		assert *encoded.as_str() == 'hello%20world'
		assert encoded.into_owned() == 'hello%20world'
	}
	assert input == 'hello'
	assert escaped == 'hello world'
}
