module parse_command

import std_path

// Translated from protocol/src/parse_command.rs at Codex
// 8e694e955ae02ca737230a5468c55d5847074072. The wrapper preserves Serde's
// internally tagged snake_case enum without V's automatic sum-type _type tag.
// JsonSchema and TS generation remain separate compile-time dependencies.
@[noinit]
pub struct ParsedCommand {
pub mut:
	variant ParsedCommandVariant
}

pub type ParsedCommandVariant = Read | ListFiles | Search | Unknown

pub struct Read {
pub mut:
	cmd  string
	name string
	// (Best effort) Path to the file being read by the command. When
	// possible, this is an absolute path, though when relative, it should
	// be resolved against the `cwd` that will be used to run the command
	// to derive the absolute path.
	path std_path.PathBuf
}

pub struct ListFiles {
pub mut:
	cmd  string
	path ?string
}

pub struct Search {
pub mut:
	cmd   string
	query ?string
	path  ?string
}

pub struct Unknown {
pub mut:
	cmd string
}

pub fn ParsedCommand.from_variant(variant ParsedCommandVariant) ParsedCommand {
	return ParsedCommand{ variant: variant }
}

pub fn (command ParsedCommand) into_variant() ParsedCommandVariant {
	return command.variant
}
