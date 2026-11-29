module parse_command

import shlex

// Translated from shell-command/src/parse_command.rs::shlex_join at Codex
// 8e694e955ae02ca737230a5468c55d5847074072. The command parser is separate.
pub fn shlex_join(tokens &[]string) string {
	return shlex.try_join(tokens) or { '<command included NUL byte>' }
}
