module serde_json

// Selected source ValueVisitor/NumberFromString/BoxedFromString branches.
// These mapping regressions are separate from the retained upstream fixtures.
fn test_private_number_and_raw_value_keys_follow_value_visitor() {
	for input, expected in {
		'{"$serde_json::private::Number":"1.2E3"}':          '1.2e+3'
		'{"$serde_json::private::Number":"-0"}':             '0'
		'{"$serde_json::private::RawValue":"[true,1e999]"}': '[true,1e+999]'
		'{"ordinary":0,"$serde_json::private::Number":"1"}': '{"ordinary":0,"$serde_json::private::Number":"1"}'
	} {
		value := from_str(&input) or { panic(err) }
		assert value.to_string() == expected
	}
	input := '{"$serde_json::private::Number":"1.2E3"}'
	buffered := deserialize_content_at_depth(&input, 0) or { panic(err) }
	assert buffered.is_object()
	assert buffered.to_string() == input
}

fn test_private_value_visitors_retain_expected_type_and_data_location() {
	for input, expected in {
		'{"$serde_json::private::Number":true}':   'invalid type: boolean `true`, expected string containing a number at line 1 column 36'
		'{"$serde_json::private::Number":1.0}':    'invalid type: number, expected string containing a number at line 1 column 35'
		'{"$serde_json::private::Number":[]}':     'invalid type: sequence, expected string containing a number at line 1 column 32'
		'{"$serde_json::private::RawValue":null}': 'invalid type: null, expected raw value at line 1 column 38'
		'{"$serde_json::private::Number":" 1"}':   'invalid number at line 1 column 1'
		'{"$serde_json::private::Number":""}':     'EOF while parsing a value at line 1 column 0'
		'{"$serde_json::private::RawValue":"["}':  'EOF while parsing a list at line 1 column 1'
	} {
		if _ := from_str(&input) {
			assert false, input
		} else {
			assert err.msg() == expected
			assert err.msg() == expected
			if err is Error {
				assert err.classify() == .data
				assert err.is_data()
				assert !err.is_eof()
				assert !err.is_syntax()
				assert !err.is_io()
				assert err.line() == 1
			} else {
				assert false, 'source Error category is retained'
			}
		}
	}
}

fn test_parser_syntax_eof_and_content_budget_remain_distinct() {
	invalid := '[true,]'
	if _ := from_str(&invalid) {
		assert false
	} else {
		assert err.msg() == 'trailing comma at line 1 column 7'
		if err is Error {
			assert err.is_syntax()
			assert err.line() == 1
			assert err.column() == 7
		} else {
			assert false
		}
	}
	unfinished := '[\n'
	if _ := from_str(&unfinished) {
		assert false
	} else {
		assert err.msg() == 'EOF while parsing a list at line 2 column 0'
		if err is Error {
			assert err.is_eof()
			assert err.line() == 2
			assert err.column() == 0
		} else {
			assert false
		}
	}
	valid := '['.repeat(126) + ']'.repeat(126)
	_ = deserialize_value_at_depth(&valid, 1) or { panic(err) }
	too_deep := '['.repeat(127) + ']'.repeat(127)
	if _ := deserialize_value_at_depth(&too_deep, 1) {
		assert false
	} else {
		assert err.msg() == 'recursion limit exceeded at line 1 column 127'
	}
	// IgnoredAny uses an explicit stack and does not enter the Value visitor's
	// recursion-limited sequence/map traversal.
	ignored := '['.repeat(256) + ']'.repeat(256)
	_ = raw_json_value(&ignored) or { panic(err) }
}
