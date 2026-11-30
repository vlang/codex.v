module realtime

fn test_all_realtime_variants_round_trip_with_flattened_source_wire_shape() ! {
	contents := [
		RealtimeItemContent.from_variant(RealtimeSessionStarted{}),
		RealtimeItemContent.from_variant(TranscriptSegment{ role: .user, text: 'hello' }),
		RealtimeItemContent.from_variant(TranscriptSegment{ role: .assistant, text: 'héllo\n' }),
		RealtimeItemContent.from_variant(BemItemPromoted{ turn_id: 'turn', item_id: 'item', presentation: BemItemPresentation.from_variant(WholeItem{}) }),
		RealtimeItemContent.from_variant(BemItemPromoted{ turn_id: 'turn', item_id: 'item', presentation: BemItemPresentation.from_variant(InlineMarkdown{}) }),
		RealtimeItemContent.from_variant(BemItemPromoted{ turn_id: 'turn', item_id: 'item', presentation: BemItemPresentation.from_variant(InlineVisualization{ index: 4294967295 }) }),
		RealtimeItemContent.from_variant(RealtimeSessionClosed{ outcome: .ended }),
		RealtimeItemContent.from_variant(RealtimeSessionClosed{ outcome: .failed }),
	]
	wires := [
		'{"type":"realtime_session_started"}',
		'{"type":"transcript_segment","role":"user","text":"hello"}',
		'{"type":"transcript_segment","role":"assistant","text":"héllo\\n"}',
		'{"type":"bem_item_promoted","turn_id":"turn","item_id":"item","presentation":{"type":"whole_item"}}',
		'{"type":"bem_item_promoted","turn_id":"turn","item_id":"item","presentation":{"type":"inline_markdown"}}',
		'{"type":"bem_item_promoted","turn_id":"turn","item_id":"item","presentation":{"type":"inline_visualization","index":4294967295}}',
		'{"type":"realtime_session_closed","outcome":"ended"}',
		'{"type":"realtime_session_closed","outcome":"failed"}',
	]
	for index in 0 .. contents.len {
		content := &contents[index]
		wire := &wires[index]
		assert content.serialize_json()! == *wire
		assert RealtimeItemContent.deserialize_json(wire)! == *content
		item := RealtimeItem{ id: 'history', realtime_session_id: 'session', content: content.clone() }
		item_wire := '{"id":"history","realtime_session_id":"session",' + (*wire)[1..]
		assert item.serialize_json()! == item_wire
		assert RealtimeItem.deserialize_json(&item_wire)! == item
		assert item.to_json() == item_wire
		assert content.to_json() == *wire
	}
}

fn test_internal_enum_sequences_and_buffered_identifiers_follow_serde_visitors() ! {
	for pair in [
		['["realtime_session_started"]', '{"type":"realtime_session_started"}'],
		['["transcript_segment","user","words"]',
			'{"type":"transcript_segment","role":"user","text":"words"}'],
		['["bem_item_promoted","turn","item",["inline_visualization",3]]',
			'{"type":"bem_item_promoted","turn_id":"turn","item_id":"item","presentation":{"type":"inline_visualization","index":3}}'],
		['["realtime_session_closed",{"ended":null}]',
			'{"type":"realtime_session_closed","outcome":"ended"}'],
	] {
		assert RealtimeItemContent.deserialize_json(&pair[0])!.serialize_json()! == pair[1]
	}
	for pair in [
		['["whole_item"]', '{"type":"whole_item"}'],
		['["inline_markdown"]', '{"type":"inline_markdown"}'],
		['["inline_visualization",4294967295]', '{"type":"inline_visualization","index":4294967295}'],
		['{"type":"inline_visualization","index":-0}', '{"type":"inline_visualization","index":0}'],
		['{"future":1e99999,"type":"whole_item"}', '{"type":"whole_item"}'],
	] {
		assert BemItemPresentation.deserialize_json(&pair[0])!.serialize_json()! == pair[1]
	}
	// serde(flatten) buffers the enum tag as Content; numeric variant indices
	// are accepted there, unlike direct JSON deserialize_identifier calls.
	buffered := '{"id":"h","realtime_session_id":"s","type":2,"turn_id":"t","item_id":"i","presentation":{"type":2,"index":-0}}'
	canonical := '{"id":"h","realtime_session_id":"s","type":"bem_item_promoted","turn_id":"t","item_id":"i","presentation":{"type":"inline_visualization","index":0}}'
	assert RealtimeItem.deserialize_json(&buffered)!.serialize_json()! == canonical
	for pair in [
		['{"type":0}', 'invalid type: integer `0`, expected variant identifier'],
		['[0]', 'invalid type: integer `0`, expected variant identifier'],
	] {
		if _ := RealtimeItemContent.deserialize_json(&pair[0]) {
			assert false
		} else {
			assert err.msg() == pair[1]
		}
	}
	negative_zero_tag := '{"id":"h","realtime_session_id":"s","type":-0}'
	if _ := RealtimeItem.deserialize_json(&negative_zero_tag) {
		assert false
	} else {
		assert err.msg() == 'invalid type: integer `0`, expected variant identifier'
	}
}

fn test_realtime_field_requirements_duplicates_and_sequence_lengths() {
	for pair in [
		['{}', 'missing field `id`'],
		['{"id":"h"}', 'missing field `realtime_session_id`'],
		['{"id":"h","realtime_session_id":"s"}', 'missing field `type`'],
		['{"id":"h","id":"x","realtime_session_id":"s","type":"realtime_session_started"}',
			'duplicate field `id`'],
		['{"id":"h","realtime_session_id":"s","realtime_session_id":"t","type":"realtime_session_started"}',
			'duplicate field `realtime_session_id`'],
		['["h","s","realtime_session_started"]', 'invalid type: sequence, expected struct RealtimeItem'],
	] {
		if _ := RealtimeItem.deserialize_json(&pair[0]) {
			assert false
		} else {
			assert err.msg() == pair[1]
		}
	}
	for pair in [
		['{}', 'missing field `type`'],
		['{"type":"transcript_segment"}', 'missing field `role`'],
		['{"type":"transcript_segment","role":"user"}', 'missing field `text`'],
		['{"type":"transcript_segment","role":"user","role":"assistant","text":"x"}',
			'duplicate field `role`'],
		['{"type":"transcript_segment","role":"user","text":"x","text":"y"}', 'duplicate field `text`'],
		['{"type":"bem_item_promoted"}', 'missing field `turn_id`'],
		['{"type":"bem_item_promoted","turn_id":"t"}', 'missing field `item_id`'],
		['{"type":"bem_item_promoted","turn_id":"t","item_id":"i"}', 'missing field `presentation`'],
		['{"type":"realtime_session_closed"}', 'missing field `outcome`'],
		['{"type":"realtime_session_started","type":"realtime_session_closed"}',
			'duplicate field `type`'],
		['[]', 'missing field `type`'],
		['["realtime_session_started",0]', 'invalid length 1, expected 0 elements in sequence'],
		['["transcript_segment"]',
			'invalid length 0, expected struct variant RealtimeItemContent::TranscriptSegment with 2 elements'],
		['["transcript_segment","user"]',
			'invalid length 1, expected struct variant RealtimeItemContent::TranscriptSegment with 2 elements'],
		['["transcript_segment","user","x",0]', 'invalid length 3, expected 2 elements in sequence'],
		['["bem_item_promoted","t","i"]',
			'invalid length 2, expected struct variant RealtimeItemContent::BemItemPromoted with 3 elements'],
		['["realtime_session_closed"]',
			'invalid length 0, expected struct variant RealtimeItemContent::RealtimeSessionClosed with 1 element'],
		['false', 'invalid type: boolean `false`, expected internally tagged enum RealtimeItemContent'],
	] {
		if _ := RealtimeItemContent.deserialize_json(&pair[0]) {
			assert false
		} else {
			assert err.msg() == pair[1]
		}
	}
}

fn test_presentation_range_null_and_content_number_behavior() {
	for pair in [
		['{"type":"inline_visualization"}', 'missing field `index`'],
		['{"type":"inline_visualization","index":0,"index":1}', 'duplicate field `index`'],
		['{"type":"inline_visualization","index":-1}', 'invalid value: integer `-1`, expected u32'],
		['{"type":"inline_visualization","index":4294967296}',
			'invalid value: integer `4294967296`, expected u32'],
		['{"type":"inline_visualization","index":1.0}', 'invalid type: map, expected u32'],
		['{"type":"inline_visualization","index":1e0}', 'invalid type: map, expected u32'],
		['{"type":"inline_visualization","index":18446744073709551616}',
			'invalid type: map, expected u32'],
		['{"type":"inline_visualization","index":null}', 'invalid type: null, expected u32'],
		['["inline_visualization"]',
			'invalid length 0, expected struct variant BemItemPresentation::InlineVisualization with 1 element'],
		['["inline_visualization",0,1]', 'invalid length 2, expected 1 element in sequence'],
		['["whole_item",0]', 'invalid length 1, expected 0 elements in sequence'],
		['{"type":"WholeItem"}',
			'unknown variant `WholeItem`, expected one of `whole_item`, `inline_markdown`, `inline_visualization`'],
	] {
		if _ := BemItemPresentation.deserialize_json(&pair[0]) {
			assert false
		} else {
			assert err.msg() == pair[1]
		}
	}
}

fn test_unit_enum_codecs_and_buffered_map_rejection() ! {
	for pair in [['"ended"', '"ended"'], ['{"failed":null}', '"failed"']] {
		assert RealtimeSessionOutcome.deserialize_json(&pair[0])!.serialize_json()! == pair[1]
	}
	for pair in [['"user"', '"user"'], ['{"assistant":null}', '"assistant"']] {
		assert RealtimeTranscriptRole.deserialize_json(&pair[0])!.serialize_json()! == pair[1]
	}
	for pair in [
		['"User"', 'unknown variant `User`, expected `user` or `assistant`'],
		['{"user":1}', 'invalid type: integer `1`, expected unit'],
		['{"user":null,"assistant":null}', 'expected value'],
		['null', 'expected value'],
	] {
		if _ := RealtimeTranscriptRole.deserialize_json(&pair[0]) {
			assert false
		} else {
			assert err.msg() == pair[1]
		}
	}
	buffered := '{"type":"transcript_segment","role":{"user":null,"assistant":null},"text":"x"}'
	if _ := RealtimeItemContent.deserialize_json(&buffered) {
		assert false
	} else {
		assert err.msg() == 'invalid value: map, expected map with a single key'
	}
}

fn test_content_unknown_fields_and_strings_are_buffered_with_utf8_validation() ! {
	wire := '{"future":{"nested":[false,null]},"type":"realtime_session_started","future":1e99999}'
	assert RealtimeItemContent.deserialize_json(&wire)!.serialize_json()! == '{"type":"realtime_session_started"}'
	invalid := [u8(0xff)].bytestr()
	// Content materializes even unknown fields. SliceRead reports invalid
	// UTF-8 at the consumed closing quote, within the raw value/key input
	// supplied by the existing field adapter.
	for pair in [
		['{"type":"transcript_segment","role":"user","text":"${invalid}"}',
			'invalid unicode code point at line 1 column 3'],
		['{"type":"realtime_session_started","future":"${invalid}"}',
			'invalid unicode code point at line 1 column 3'],
		['{"type":"realtime_session_started","${invalid}":null}',
			'invalid unicode code point at line 1 column 38'],
	] {
		if _ := RealtimeItemContent.deserialize_json(&pair[0]) {
			assert false
		} else {
			assert err.msg() == pair[1]
		}
	}
}
