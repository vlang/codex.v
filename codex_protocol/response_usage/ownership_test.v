module response_usage

import json2

struct RecordedDebug {
mut:
	fields []string
	fail   bool
}

fn (mut formatter RecordedDebug) debug_struct_field2_finish(type_name &string, first_name &string, first &BorrowedAmount, second_name &string, second &BorrowedMetadata) ! {
	if formatter.fail { return error('formatter failed') }
	formatter.fields << type_name.clone()
	formatter.fields << first_name.clone()
	if amount := first.owner.amount {
		formatter.fields << 'Some:${amount}'
	} else {
		formatter.fields << 'None'
	}
	formatter.fields << second_name.clone()
	if metadata := second.owner.metadata {
		formatter.fields << 'Some:${metadata.to_string()}'
	} else {
		formatter.fields << 'None'
	}
}

struct Envelope {
	usage ResponseUsageMetadata
}

fn owned(text string) string {
	$if ownership ? {
		return text.to_owned()
	}
	return text.clone()
}

fn test_borrowed_derive_traits_retain_both_optional_owners() {
	encoded := owned('{"amount":"12.50","metadata":{"nested":["owned",true]}}')
	usage := ResponseUsageMetadata.deserialize_json(&encoded) or { panic(err) }
	mut cloned := usage.clone()
	for _ in 0 .. 2 {
		assert usage == cloned
		assert usage.serialize_json() or { panic(err) } == encoded
		assert usage.to_json() == encoded
		mut formatter := RecordedDebug{}
		usage.debug_fmt(mut formatter) or { panic(err) }
		assert formatter.fields == ['ResponseUsageMetadata', 'amount', 'Some:12.50', 'metadata',
			'Some:{"nested":["owned",true]}']
	}
	assert json2.encode(Envelope{ usage: usage.clone() }) == '{"usage":${encoded}}'
	cloned.amount = owned('changed')
	cloned.metadata = none
	assert usage != cloned
	assert usage.serialize_json() or { panic(err) } == encoded
	assert encoded == '{"amount":"12.50","metadata":{"nested":["owned",true]}}'
	mut failing := RecordedDebug{ fail: true }
	usage.debug_fmt(mut failing) or {
		assert err.msg() == 'formatter failed'
		assert usage.serialize_json() or { panic(err) } == encoded
		return
	}
	assert false
}

fn test_derive_debug_retains_absent_option_discriminants() {
	usage := ResponseUsageMetadata{}
	for _ in 0 .. 2 {
		mut formatter := RecordedDebug{}
		usage.debug_fmt(mut formatter) or { panic(err) }
		assert formatter.fields == ['ResponseUsageMetadata', 'amount', 'None', 'metadata', 'None']
	}
	assert usage == ResponseUsageMetadata{}
}
