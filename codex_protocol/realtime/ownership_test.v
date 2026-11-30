module realtime

fn heap_string(value string) string {
	$if ownership ? {
		return value.to_owned()
	}
	return value.clone()
}

struct DebugRecorder {
mut:
	names []string
	fail  bool
}

fn (mut recorder DebugRecorder) write_str(name &string) ! {
	if recorder.fail { return error('formatter failed') }
	recorder.names << name.clone()
}

fn (mut recorder DebugRecorder) debug_struct_field1_finish[A](name &string, first &string, value &A) ! {
	recorder.write_str(name)!
	recorder.write_str(first)!
	$if A is u32 {
		assert *value <= u32(4294967295)
	}
}

fn (mut recorder DebugRecorder) debug_struct_field2_finish[A, B](name &string, first &string, first_value &A, second &string, second_value &B) ! {
	recorder.write_str(name)!
	recorder.write_str(first)!
	recorder.write_str(second)!
	$if B is string {
		assert second_value.len > 0
	}
}

fn (mut recorder DebugRecorder) debug_struct_field3_finish[A, B, C](name &string, first &string, first_value &A, second &string, second_value &B, third &string, third_value &C) ! {
	recorder.write_str(name)!
	recorder.write_str(first)!
	recorder.write_str(second)!
	recorder.write_str(third)!
	$if A is string {
		assert first_value.len > 0
	}
	$if B is string {
		assert second_value.len > 0
	}
}

fn test_repeated_serde_clone_equality_and_debug_borrow_heap_owned_realtime_values() ! {
	item := RealtimeItem{
		id:                  heap_string('history')
		realtime_session_id: heap_string('session')
		content:             RealtimeItemContent.from_variant(BemItemPromoted{
			turn_id:      heap_string('turn')
			item_id:      heap_string('item')
			presentation: BemItemPresentation.from_variant(InlineVisualization{ index: 7 })
		})
	}
	for _ in 0 .. 2 {
		copy := item.clone()
		assert copy == item
		wire := item.serialize_json()!
		for _ in 0 .. 2 {
			assert RealtimeItem.deserialize_json(&wire)! == item
		}
		assert wire.len > 0
		mut recorder := DebugRecorder{}
		item.debug_fmt(mut recorder)!
		item.content.debug_fmt(mut recorder)!
		assert recorder.names == ['RealtimeItem', 'id', 'realtime_session_id', 'content',
			'BemItemPromoted', 'turn_id', 'item_id', 'presentation']
	}
	assert item.id == 'history'
	assert item.realtime_session_id == 'session'
	content := &item.content.variant
	if content is BemItemPromoted {
		assert content.turn_id == 'turn'
		assert content.item_id == 'item'
		assert content.presentation == BemItemPresentation.from_variant(InlineVisualization{ index: 7 })
	} else {
		assert false
	}
	mut changed := item.clone()
	changed.id = heap_string('changed')
	assert changed != item
	assert item.id == 'history'
}

fn test_debug_variant_dispatch_and_errors_preserve_source_names() ! {
	contents := [
		RealtimeItemContent.from_variant(RealtimeSessionStarted{}),
		RealtimeItemContent.from_variant(TranscriptSegment{ role: .assistant, text: heap_string('words') }),
		RealtimeItemContent.from_variant(RealtimeSessionClosed{ outcome: .failed }),
	]
	for index in 0 .. contents.len {
		content := &contents[index]
		mut recorder := DebugRecorder{}
		content.debug_fmt(mut recorder)!
		assert recorder.names == [['RealtimeSessionStarted'], ['TranscriptSegment', 'role', 'text'],
			['RealtimeSessionClosed', 'outcome']][index]
		assert content.clone() == *content
		mut failing := DebugRecorder{ fail: true }
		if _ := content.debug_fmt(mut failing) {
			assert false
		} else {
			assert err.msg() == 'formatter failed'
		}
	}
	presentations := [
		BemItemPresentation.from_variant(WholeItem{}),
		BemItemPresentation.from_variant(InlineMarkdown{}),
		BemItemPresentation.from_variant(InlineVisualization{ index: 3 }),
	]
	for index in 0 .. presentations.len {
		presentation := &presentations[index]
		mut recorder := DebugRecorder{}
		presentation.debug_fmt(mut recorder)!
		assert recorder.names == [['WholeItem'], ['InlineMarkdown'], ['InlineVisualization', 'index']][index]
		assert presentation.clone() == *presentation
		mut failing := DebugRecorder{ fail: true }
		if _ := presentation.debug_fmt(mut failing) {
			assert false
		} else {
			assert err.msg() == 'formatter failed'
		}
	}
	for role in [RealtimeTranscriptRole.user, .assistant] {
		mut recorder := DebugRecorder{}
		role.debug_fmt(mut recorder)!
		assert recorder.names == [if role == .user { 'User' } else { 'Assistant' }]
		assert role.clone() == role
		assert role.to_json() == role.serialize_json()!
	}
	for outcome in [RealtimeSessionOutcome.ended, .failed] {
		mut recorder := DebugRecorder{}
		outcome.debug_fmt(mut recorder)!
		assert recorder.names == [if outcome == .ended { 'Ended' } else { 'Failed' }]
		assert outcome.clone() == outcome
		assert outcome.to_json() == outcome.serialize_json()!
	}
}

fn test_sum_equality_distinguishes_variants_payloads_and_consuming_boundaries() {
	a := RealtimeItemContent.from_variant(TranscriptSegment{ role: .user, text: heap_string('first') })
	b := RealtimeItemContent.from_variant(TranscriptSegment{ role: .user, text: heap_string('second') })
	c := RealtimeItemContent.from_variant(TranscriptSegment{ role: .assistant, text: heap_string('first') })
	assert a != b
	assert a != c
	assert a != RealtimeItemContent.from_variant(RealtimeSessionStarted{})
	assert BemItemPresentation.from_variant(WholeItem{}) != BemItemPresentation.from_variant(InlineMarkdown{})
	assert BemItemPresentation.from_variant(InlineVisualization{ index: 1 }) != BemItemPresentation.from_variant(InlineVisualization{ index: 2 })
	consumed := a.clone().into_variant()
	assert consumed is TranscriptSegment
	assert a.clone() == a
	presentation := BemItemPresentation.from_variant(InlineVisualization{ index: 9 })
	payload := presentation.clone().into_variant()
	assert payload is InlineVisualization
	assert presentation.clone() == presentation
}
