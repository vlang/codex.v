module url

// url 2.5.8 query_pairs_mut documentation example, including its fragment.
fn test_success_page_query_pairs_mut_source_example() {
	input := 'https://example.net?lang=fr#nav'
	mut parsed := Url.parse(&input) or { panic(err) }
	assert *parsed.query().value == 'lang=fr'
	foo := 'foo'
	bar := 'bar'
	mut serializer := parsed.query_pairs_mut()
	serializer.append_pair(&foo, &bar)
	assert *parsed.query().value == 'lang=fr&foo=bar'
	assert parsed.to_string() == 'https://example.net/?lang=fr&foo=bar#nav'
	bar_baz := 'bar & baz'
	saisons := 'saisons'
	seasons := 'Été+hiver'
	serializer.clear()
	serializer.append_pair(&foo, &bar_baz)
	serializer.append_pair(&saisons, &seasons)
	assert *parsed.query().value == 'foo=bar+%26+baz&saisons=%C3%89t%C3%A9%2Bhiver'
	assert parsed.to_string() == 'https://example.net/?foo=bar+%26+baz&saisons=%C3%89t%C3%A9%2Bhiver#nav'
	serializer.clear()
	assert parsed.to_string() == 'https://example.net/?#nav'
}

// url 2.5.8 query_pairs documentation example retains borrowed Cow values.
fn test_success_page_query_pairs_source_example() {
	input := 'https://example.com/products?page=2&sort=desc'
	parsed := Url.parse(&input) or { panic(err) }
	mut pairs := parsed.query_pairs()
	page := pairs.next() or { panic('missing page') }
	assert !page.key.is_owned
	assert !page.value.is_owned
	assert page.key.into_owned() == 'page'
	assert page.value.into_owned() == '2'
	sort := pairs.next() or { panic('missing sort') }
	assert !sort.key.is_owned
	assert !sort.value.is_owned
	assert sort.key.into_owned() == 'sort'
	assert sort.value.into_owned() == 'desc'
	assert pairs.next() == none
}

// percent-encoding 2.3.2's percent_encode_byte test covers the entire table.
fn test_success_page_percent_encode_byte_source_test() {
	for i in 0 .. 256 {
		assert success_page_percent_encode_byte(u8(i)) == '%${i:02X}'
	}
}

// percent-encoding's UTF-8 and invalid-UTF-8 fixtures exercise the same decode
// path used by form_urlencoded, including the source's U+FFFD replacement.
fn test_success_page_form_percent_decode_source_fixtures() {
	inputs := ['foo%20bar%3f', '%F0%9F%92%96', '%00%9F%92%96']
	expected := ['foo bar?', '💖', '\x00���']
	for index in 0 .. inputs.len {
		decoded := success_page_form_decode(&inputs[index], 0, inputs[index].len)
		assert decoded.into_owned() == expected[index]
	}
}

fn test_success_page_query_iterator_retains_owned_url_and_decodes_once() {
	mut input := 'https://example.com/?plain=value&&plus=a+b%2Bc&bad=%1G%&empty=&flag#fragment'.clone()
	$if ownership ? {
		input = input.to_owned()
	}
	parsed := Url.parse(&input) or { panic(err) }
	clone := parsed.clone()
	for _ in 0 .. 2 {
		mut pairs := parsed.query_pairs()
		mut keys := []string{}
		mut values := []string{}
		for {
			pair := pairs.next() or { break }
			keys << pair.key.into_owned()
			values << pair.value.into_owned()
		}
		assert keys == ['plain', 'plus', 'bad', 'empty', 'flag']
		assert values == ['value', 'a b+c', '%1G%', '', '']
		assert parsed == clone
		assert *parsed.fragment().value == 'fragment'
	}
	assert parsed.to_string() == input
	assert clone.to_string() == input
}

fn test_success_page_clearing_query_matches_opaque_path_source_cleanup() {
	input := 'data:opaque  ?old=query'
	mut parsed := Url.parse(&input) or { panic(err) }
	parsed.set_query(BorrowedString{})
	assert parsed.to_string() == 'data:opaque'
	with_fragment := 'data:opaque  ?old=query#fragment'
	mut fragmented := Url.parse(&with_fragment) or { panic(err) }
	fragmented.set_query(BorrowedString{})
	assert fragmented.to_string() == 'data:opaque  #fragment'
}

// String::from_utf8_lossy examples from Rust 1.95.0's alloc/src/string.rs.
fn test_success_page_utf8_lossy_truncated_and_invalid_sequences() {
	inputs := ['Hello%20%F0%90%80World', '%F0%90%80', '%ED%A0%80', '%E0%80%80', '%F4%90%80%80']
	expected := ['Hello �World', '�', '���', '���', '����']
	for index in 0 .. inputs.len {
		decoded := success_page_form_decode(&inputs[index], 0, inputs[index].len)
		assert decoded.into_owned() == expected[index]
	}
}
