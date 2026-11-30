module memory_citation

// Clone owns each vector and its resource-bearing elements at the corresponding
// source derive(Clone) boundary. PartialEq/Eq compare contents and source order.
pub fn (citation &MemoryCitation) clone() MemoryCitation {
	mut entries := []MemoryCitationEntry{cap: citation.entries.len}
	for index in 0 .. citation.entries.len { entries << citation.entries[index].clone() }
	mut rollout_ids := []string{cap: citation.rollout_ids.len}
	for index in 0 .. citation.rollout_ids.len {
		rollout_ids << citation.rollout_ids[index].clone()
	}
	return MemoryCitation{ entries: entries, rollout_ids: rollout_ids }
}

pub fn (entry &MemoryCitationEntry) clone() MemoryCitationEntry {
	return MemoryCitationEntry{ path: entry.path.clone(), line_start: entry.line_start, line_end: entry.line_end, note: entry.note.clone() }
}

pub fn (citation &MemoryCitation) == (other &MemoryCitation) bool {
	return citation.entries == other.entries && citation.rollout_ids == other.rollout_ids
}

pub fn (entry &MemoryCitationEntry) == (other &MemoryCitationEntry) bool {
	return entry.path == other.path && entry.line_start == other.line_start
		&& entry.line_end == other.line_end && entry.note == other.note
}

// Debug follows Rust's derive dispatch. Field formatting and failures stay with
// the caller's formatter; Rust field names are retained rather than wire names.
pub fn (citation &MemoryCitation) debug_fmt[F](mut formatter F) ! {
	name := 'MemoryCitation'
	entries_name := 'entries'
	rollouts_name := 'rollout_ids'
	formatter.debug_struct_field2_finish(&name, &entries_name, &citation.entries, &rollouts_name, &citation.rollout_ids)!
}

pub fn (entry &MemoryCitationEntry) debug_fmt[F](mut formatter F) ! {
	name := 'MemoryCitationEntry'
	path_name := 'path'
	start_name := 'line_start'
	end_name := 'line_end'
	note_name := 'note'
	formatter.debug_struct_field4_finish(&name, &path_name, &entry.path, &start_name,
		&entry.line_start, &end_name, &entry.line_end, &note_name, &entry.note)!
}
