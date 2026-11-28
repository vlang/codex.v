module codex_utils_absolute_path

#include "@VMODROOT/codex_utils_absolute_path/guard_native.h"

fn C.codex_absolute_path_guard_get(i32, &usize) &char
fn C.codex_absolute_path_guard_set(i32, &char, usize)

fn guard_value(home bool) ?string {
	mut length := usize(0)
	native := C.codex_absolute_path_guard_get(i32(home), &length)
	if native == unsafe { nil } { return none }
	return unsafe { native.vstring_with_len(int(length)).clone() }
}

fn set_guard_value(home bool, value &string) {
	C.codex_absolute_path_guard_set(i32(home), value.str, usize(value.len))
}

fn clear_guard_value(home bool) {
	C.codex_absolute_path_guard_set(i32(home), unsafe { nil }, 0)
}

fn absolute_path_home() ?string { return guard_value(true) }
