module memory_citation

fn heap_string(value string) string {
	$if ownership ? {
		return value.to_owned()
	}
	return value.clone()
}

struct CitationFormatter {
mut:
	values []string
	fail   bool
}

fn (mut formatter CitationFormatter) debug_struct_field2_finish(name &string, entries_name &string, entries &[]MemoryCitationEntry, ids_name &string, ids &[]string) ! {
	if formatter.fail { return error('formatter failed') }
	formatter.values << name.clone()
	formatter.values << entries_name.clone()
	for index in 0 .. entries.len { formatter.values << (*entries)[index].path.clone() }
	formatter.values << ids_name.clone()
	for index in 0 .. ids.len { formatter.values << (*ids)[index].clone() }
}

fn (mut formatter CitationFormatter) debug_struct_field4_finish(name &string, path_name &string, path &string, start_name &string, start &u32, end_name &string, end &u32, note_name &string, note &string) ! {
	if formatter.fail { return error('formatter failed') }
	formatter.values << name.clone()
	formatter.values << path_name.clone()
	formatter.values << path.clone()
	formatter.values << start_name.clone()
	formatter.values << (*start).str()
	formatter.values << end_name.clone()
	formatter.values << (*end).str()
	formatter.values << note_name.clone()
	formatter.values << note.clone()
}

fn test_clone_codecs_and_debug_retain_heap_owned_citation_arrays() ! {
	citation := MemoryCitation{
		entries:     [MemoryCitationEntry{ path: heap_string('memory.md'), line_start: 7, line_end: 9, note: heap_string('context') }]
		rollout_ids: [heap_string('rollout')]
	}
	for _ in 0 .. 2 {
		copy := citation.clone()
		assert copy == citation
		wire := citation.serialize_json()!
		for _ in 0 .. 2 {
			assert MemoryCitation.deserialize_json(&wire)! == citation
		}
		assert wire.len > 0
		mut formatter := CitationFormatter{}
		citation.debug_fmt(mut formatter)!
		assert formatter.values == ['MemoryCitation', 'entries', 'memory.md', 'rollout_ids', 'rollout']
		mut entry_formatter := CitationFormatter{}
		citation.entries[0].debug_fmt(mut entry_formatter)!
		assert entry_formatter.values == ['MemoryCitationEntry', 'path', 'memory.md', 'line_start',
			'7', 'line_end', '9', 'note', 'context']
	}
	mut changed := citation.clone()
	changed.entries[0].path = heap_string('changed.md')
	changed.rollout_ids[0] = heap_string('other-rollout')
	assert changed != citation
	assert citation.entries[0].path == 'memory.md'
	assert citation.entries[0].note == 'context'
	assert citation.rollout_ids == ['rollout']
	mut failing := CitationFormatter{ fail: true }
	if _ := citation.debug_fmt(mut failing) {
		assert false
	} else {
		assert err.msg() == 'formatter failed'
	}
	if _ := citation.entries[0].debug_fmt(mut failing) {
		assert false
	} else {
		assert err.msg() == 'formatter failed'
	}
	assert citation.clone() == citation
}

fn test_equality_preserves_all_entry_fields_and_vector_order() {
	entry := MemoryCitationEntry{ path: heap_string('p'), line_start: 1, line_end: 2, note: heap_string('n') }
	assert entry == entry.clone()
	assert entry != MemoryCitationEntry{ path: 'q', line_start: 1, line_end: 2, note: 'n' }
	assert entry != MemoryCitationEntry{ path: 'p', line_start: 0, line_end: 2, note: 'n' }
	assert entry != MemoryCitationEntry{ path: 'p', line_start: 1, line_end: 3, note: 'n' }
	assert entry != MemoryCitationEntry{ path: 'p', line_start: 1, line_end: 2, note: 'm' }
	a := MemoryCitation{ entries: [entry.clone()], rollout_ids: [heap_string('a'), heap_string('b')] }
	b := MemoryCitation{ entries: [entry.clone()], rollout_ids: [heap_string('b'), heap_string('a')] }
	assert a != b
	assert a != MemoryCitation{ rollout_ids: [heap_string('a'), heap_string('b')] }
	assert entry.path == 'p'
	assert entry.note == 'n'
}
