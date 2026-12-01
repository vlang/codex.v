module parse_command

// Explicit derived Clone and PartialEq/Eq dispatch on the active Rust variant.
// PathBuf equality uses native lexical components, rather than its raw bytes.
pub fn (command &ParsedCommand) clone() ParsedCommand {
	value := &command.variant
	match value {
		Read {
			return ParsedCommand.from_variant(Read{ cmd: value.cmd.clone(), name: value.name.clone(), path: value.path.clone() })
		}
		ListFiles {
			mut path := ?string(none)
			if text := value.path { path = text.clone() }
			return ParsedCommand.from_variant(ListFiles{ cmd: value.cmd.clone(), path: path })
		}
		Search {
			mut query := ?string(none)
			if text := value.query { query = text.clone() }
			mut path := ?string(none)
			if text := value.path { path = text.clone() }
			return ParsedCommand.from_variant(Search{ cmd: value.cmd.clone(), query: query, path: path })
		}
		Unknown { return ParsedCommand.from_variant(Unknown{ cmd: value.cmd.clone() }) }
	}
}

pub fn (command &ParsedCommand) equals(other &ParsedCommand) bool {
	value := &command.variant
	other_value := &other.variant
	match value {
		Read {
			if other_value is Read {
				return value.cmd == other_value.cmd && value.name == other_value.name && value.path.equals(&other_value.path)
			}
		}
		ListFiles {
			if other_value is ListFiles {
				return value.cmd == other_value.cmd && value.path == other_value.path
			}
		}
		Search {
			if other_value is Search {
				return value.cmd == other_value.cmd && value.query == other_value.query && value.path == other_value.path
			}
		}
		Unknown {
			if other_value is Unknown { return value.cmd == other_value.cmd }
		}
	}
	return false
}

pub fn (command &ParsedCommand) == (other &ParsedCommand) bool {
	return command.equals(other)
}

// These borrowed views retain Option<String>'s original owner because V cannot
// safely construct an &?string. They do not clone or move a field for Debug.
pub struct BorrowedListPath {
pub:
	owner &ListFiles
}

pub struct BorrowedSearchQuery {
pub:
	owner &Search
}

pub struct BorrowedSearchPath {
pub:
	owner &Search
}

// Debug preserves source variant/field names and delegates formatting/errors.
pub fn (command &ParsedCommand) debug_fmt[F](mut formatter F) ! {
	value := &command.variant
	cmd_name := 'cmd'
	match value {
		Read {
			name := 'Read'
			name_name := 'name'
			path_name := 'path'
			mut builder := formatter.debug_struct(&name)
			builder.field(&cmd_name, &value.cmd)
			builder.field(&name_name, &value.name)
			builder.field(&path_name, &value.path)
			builder.finish()!
		}
		ListFiles {
			name := 'ListFiles'
			path_name := 'path'
			path := BorrowedListPath{ owner: value }
			mut builder := formatter.debug_struct(&name)
			builder.field(&cmd_name, &value.cmd)
			builder.field(&path_name, &path)
			builder.finish()!
		}
		Search {
			name := 'Search'
			query_name := 'query'
			path_name := 'path'
			query := BorrowedSearchQuery{ owner: value }
			path := BorrowedSearchPath{ owner: value }
			mut builder := formatter.debug_struct(&name)
			builder.field(&cmd_name, &value.cmd)
			builder.field(&query_name, &query)
			builder.field(&path_name, &path)
			builder.finish()!
		}
		Unknown {
			name := 'Unknown'
			mut builder := formatter.debug_struct(&name)
			builder.field(&cmd_name, &value.cmd)
			builder.finish()!
		}
	}
}
