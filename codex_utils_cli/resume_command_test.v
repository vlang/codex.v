module codex_utils_cli

import codex_protocol.thread_id

fn test_prefers_name_over_id() ! {
	id_source := '123e4567-e89b-12d3-a456-426614174000'
	id := thread_id.from_string(&id_source)!
	name := 'my-thread'
	command := resume_command(BorrowedThreadName{true, &name}, BorrowedResumeThreadId{true, &id})
	assert command? == 'codex resume my-thread'
}

fn test_formats_thread_id_when_name_is_missing() ! {
	id_source := '123e4567-e89b-12d3-a456-426614174000'
	id := thread_id.from_string(&id_source)!
	command := resume_command(BorrowedThreadName{}, BorrowedResumeThreadId{true, &id})
	assert command? == 'codex resume 123e4567-e89b-12d3-a456-426614174000'
}

fn test_returns_none_without_a_resume_target() {
	command := resume_command(BorrowedThreadName{}, BorrowedResumeThreadId{})
	assert command == none
}

fn test_quotes_thread_names_when_needed() ! {
	dash_name := '-starts-with-dash'
	command := resume_command(BorrowedThreadName{true, &dash_name}, BorrowedResumeThreadId{})
	assert command? == 'codex resume -- -starts-with-dash'
	spaced_name := 'two words'
	spaced_command := resume_command(BorrowedThreadName{true, &spaced_name}, BorrowedResumeThreadId{})
	assert spaced_command? == "codex resume 'two words'"
	quote_name := "quote'case"
	quote_command := resume_command(BorrowedThreadName{true, &quote_name}, BorrowedResumeThreadId{})
	assert quote_command? == 'codex resume "quote\'case"'
}

fn test_resume_hint_names_picker_item_with_id() ! {
	id_source := '123e4567-e89b-12d3-a456-426614174000'
	id := thread_id.from_string(&id_source)!
	name := 'my-thread'
	hint := resume_hint(BorrowedThreadName{true, &name}, BorrowedResumeThreadId{true, &id})
	assert hint? == 'codex resume, then select my-thread (123e4567-e89b-12d3-a456-426614174000)'
}

fn test_resume_hint_uses_direct_id_command_without_name() ! {
	id_source := '123e4567-e89b-12d3-a456-426614174000'
	id := thread_id.from_string(&id_source)!
	hint := resume_hint(BorrowedThreadName{}, BorrowedResumeThreadId{true, &id})
	assert hint? == 'codex resume 123e4567-e89b-12d3-a456-426614174000'
}

fn test_resume_hint_requires_thread_id() {
	name := 'my-thread'
	hint := resume_hint(BorrowedThreadName{true, &name}, BorrowedResumeThreadId{})
	assert hint == none
}
