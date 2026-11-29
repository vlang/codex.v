// Copyright 2015 Nicholas Allegra (comex).
// Licensed under Apache-2.0 or MIT; see LICENSE-APACHE and LICENSE-MIT.

module shlex

import strings

// STUB: shlex::split's POSIX lexer, pinned to 1.3.0; quotes, escaping, comments,
// newline continuation, NUL acceptance, and malformed-input None are preserved.
pub fn split(command &string) ?[]string {
	mut parts := []string{}
	mut index := 0
	for index < command.len {
		for index < command.len {
			character := (*command)[index]
			if character in [` `, `\t`, `\n`] {
				index++
			} else if character == `#` {
				for index < command.len && (*command)[index] != `\n` {
					index++
				}
			} else {
				break
			}
		}
		if index == command.len {
			break
		}
		mut word := strings.new_builder(0)
		for index < command.len {
			character := (*command)[index]
			index++
			if character in [` `, `\t`, `\n`] {
				break
			}
			if character == `\\` {
				if index == command.len {
					return none
				}
				if (*command)[index] != `\n` {
					word.write_u8((*command)[index])
				}
				index++
			} else if character == `'` {
				for index < command.len && (*command)[index] != `'` {
					word.write_u8((*command)[index])
					index++
				}
				if index == command.len {
					return none
				}
				index++
			} else if character == `"` {
				mut closed := false
				for index < command.len {
					quoted := (*command)[index]
					index++
					if quoted == `"` {
						closed = true
						break
					}
					if quoted == `\\` {
						if index == command.len {
							return none
						}
						escaped := (*command)[index]
						index++
						if escaped in [`$`, `\u0060`, `"`, `\\`] {
							word.write_u8(escaped)
						} else if escaped != `\n` {
							word.write_u8(`\\`)
							word.write_u8(escaped)
						}
					} else {
						word.write_u8(quoted)
					}
				}
				if !closed {
					return none
				}
			} else {
				word.write_u8(character)
			}
		}
		parts << word.str()
	}
	return parts
}
