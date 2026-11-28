module base64

struct DecodeCase {
	input    string
	expected DecodeError
}

fn test_url_safe_no_pad_rejects_padding_alphabet_length_and_trailing_bits() {
	cases := [
		DecodeCase{'Zg==', DecodeError{ kind: .invalid_padding }},
		DecodeCase{'AAA=', DecodeError{ kind: .invalid_padding }},
		DecodeCase{'A===', DecodeError{ kind: .invalid_byte, index: 1, symbol: `=` }},
		DecodeCase{'AA=A', DecodeError{ kind: .invalid_byte, index: 2, symbol: `=` }},
		DecodeCase{'AAAAA', DecodeError{ kind: .invalid_length, input_length: 5 }},
		DecodeCase{'!!!!?', DecodeError{ kind: .invalid_byte, index: 4, symbol: `?` }},
		DecodeCase{'Zm8+', DecodeError{ kind: .invalid_byte, index: 3, symbol: `+` }},
		DecodeCase{'Zm8/', DecodeError{ kind: .invalid_byte, index: 3, symbol: `/` }},
		DecodeCase{'Zh', DecodeError{ kind: .invalid_last_symbol, index: 1, symbol: `h` }},
		DecodeCase{'Zm9', DecodeError{ kind: .invalid_last_symbol, index: 2, symbol: `9` }},
	]
	for index in 0 .. cases.len {
		case := &cases[index]
		if _ := url_safe_no_pad.decode(&case.input) {
			assert false, 'accepted invalid base64 ${case.input}'
		} else {
			assert err is DecodeError
			if err is DecodeError {
				assert err == case.expected
				assert err.msg() == case.expected.msg()
			}
		}
	}
}

fn test_url_safe_no_pad_roundtrips_borrowed_owners() {
	for expected in ['', 'f', 'fo', 'foo', 'foob', 'fooba', 'foobar', '\xff\xff\xff'] {
		bytes := expected.bytes()
		mut encoded := url_safe_no_pad.encode(&bytes)
		$if ownership ? {
			encoded = encoded.to_owned()
		}
		first := url_safe_no_pad.decode(&encoded)!
		second := url_safe_no_pad.decode(&encoded)!
		assert first.bytestr() == expected
		assert second.bytestr() == expected
		assert encoded == url_safe_no_pad.encode(&bytes)
		assert !encoded.contains('=')
	}
}
