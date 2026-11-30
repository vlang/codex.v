// Shared formatting for user-facing `codex resume` command hints.
module codex_utils_cli

import codex_protocol.thread_id
import codex_shell_command.parse_command

// Translated from utils/cli/src/resume_command.rs at Codex
// 8e694e955ae02ca737230a5468c55d5847074072.

// Copy-equivalent representation of Rust's Option<&str>. The owner must outlive
// the call, and the name is never copied until Rust's str::to_string boundary.
pub struct BorrowedThreadName {
pub:
	has_value bool
	value     &string = unsafe { nil }
}

pub fn resume_command(thread_name BorrowedThreadName, id ?thread_id.ThreadId) ?string {
	resume_target := if thread_name.has_value && thread_name.value.len != 0 {
		thread_name.value.clone()
	} else if value := id {
		value.str()
	} else {
		return none
	}
	needs_double_dash := resume_target.starts_with('-')
	tokens := [resume_target]
	escaped := parse_command.shlex_join(&tokens)
	if needs_double_dash {
		return 'codex resume -- ${escaped}'
	}
	return 'codex resume ${escaped}'
}

pub fn resume_hint(thread_name BorrowedThreadName, id ?thread_id.ThreadId) ?string {
	value := id or { return none }
	if thread_name.has_value && thread_name.value.len != 0 {
		return 'codex resume, then select ${*thread_name.value} (${value.str()})'
	}
	return resume_command(BorrowedThreadName{}, value)
}
