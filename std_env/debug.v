module std_env

// The selected source Debug implementations borrow the remaining snapshot;
// they do not advance or validate the Unicode-only Vars iterator.
pub fn (vars &Vars) debug() string {
	return 'Vars { inner: ${vars.inner.debug_entries()} }'
}

pub fn (vars &VarsOs) debug() string {
	return 'VarsOs { inner: ${vars.debug_entries()} }'
}

fn (vars &VarsOs) debug_entries() string {
	mut entries := []string{}
	$if windows {
		// Env::fmt clones only its pointer iterator, retaining the wide owner.
		mut cursor := WideEnvironmentCursor{ position: vars.cursor.position }
		for {
			entry := next_wide_environment(&vars.wide, mut cursor) or { break }
			entries << '(${entry.name.debug()}, ${entry.value.debug()})'
		}
	} $else {
		remaining := vars.entries.as_slice()
		for index in 0 .. remaining.len {
			entries << '(${(*remaining)[index].name.debug()}, ${(*remaining)[index].value.debug()})'
		}
	}
	return '[' + entries.join(', ') + ']'
}
