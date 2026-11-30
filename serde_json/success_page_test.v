module serde_json

fn test_success_page_from_slice_rejects_source_invalid_utf8_fixtures() {
	// serde_json 1.0.149 tests/test.rs test_parse_string byte fixtures. The
	// string parser now retains the original line/column errors.
	first := [u8(`"`), 159, 146, 150, `"`]
	second := [u8(`"`), 92, `n`, 159, 146, 150, `"`]
	for index, bytes in [first, second] {
		if _ := from_slice(&bytes) {
			assert false
		} else {
			assert err.msg() == 'invalid unicode code point at line 1 column ${if index == 0 {
				5
			} else {
				7
			}}'
		}
	}
}

fn test_success_page_from_slice_borrows_owned_input_repeatedly() {
	mut input := '{"https://api.openai.com/auth":{"organization_id":"org_123"}}'.clone()
	$if ownership ? {
		input = input.to_owned()
	}
	bytes := input.bytes()
	for _ in 0 .. 2 {
		value := from_slice(&bytes) or { panic(err) }
		name := 'https://api.openai.com/auth'
		claims := value.get(&name)
		assert claims.has_value
		org := 'organization_id'
		organization := claims.value.get(&org)
		assert *organization.value.as_str().value == 'org_123'
	}
	assert bytes.bytestr() == '{"https://api.openai.com/auth":{"organization_id":"org_123"}}'
}
