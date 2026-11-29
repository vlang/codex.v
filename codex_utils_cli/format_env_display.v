module codex_utils_cli

import std_iter

// Translated from utils/cli/src/format_env_display.rs at Codex
// 8e694e955ae02ca737230a5468c55d5847074072.

// V cannot reliably represent Option<&HashMap<...>> as an optional resource
// reference. This Copy-equivalent view keeps the original map borrowed.
pub struct BorrowedEnvDisplayMap {
pub:
	has_value bool
	value     &map[string]string = unsafe { nil }
}

pub fn format_env_display[S](env BorrowedEnvDisplayMap, env_vars &[]S) string {
	mut parts := []string{}
	if env.has_value {
		// Only keys are observed in Rust's sorted (key, value) references.
		// V map.keys() returns an owned key list, so this mapping temporarily
		// clones the keys where Rust can collect borrowed map-entry references.
		mut keys := env.value.keys()
		keys.sort()
		for index in 0 .. keys.len {
			parts << '${keys[index]}=*****'
		}
	}
	if env_vars.len != 0 {
		mut variables := std_iter.borrowed_slice(env_vars).into_iter()
		for {
			variable := variables.next() or { break }
			parts << '${*variable.as_ref()}=*****'
		}
	}
	if parts.len == 0 {
		return '-'
	}
	return parts.join(', ')
}
