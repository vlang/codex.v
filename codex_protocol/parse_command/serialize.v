module parse_command

import serde_json

// serde_derive writes the internal type tag first, then each declared field.
// Option<String> fields have no skip attribute and are emitted as null.
pub fn (command &ParsedCommand) serialize_json() !string {
	value := &command.variant
	match value {
		Read {
			return '{"type":"read","cmd":${serde_json.quote_string(&value.cmd)},"name":${serde_json.quote_string(&value.name)},"path":${value.path.serialize_json()!}}'
		}
		ListFiles {
			mut path := 'null'
			if text := value.path { path = serde_json.quote_string(&text) }
			return '{"type":"list_files","cmd":${serde_json.quote_string(&value.cmd)},"path":${path}}'
		}
		Search {
			mut query := 'null'
			if text := value.query { query = serde_json.quote_string(&text) }
			mut path := 'null'
			if text := value.path { path = serde_json.quote_string(&text) }
			return '{"type":"search","cmd":${serde_json.quote_string(&value.cmd)},"query":${query},"path":${path}}'
		}
		Unknown { return '{"type":"unknown","cmd":${serde_json.quote_string(&value.cmd)}}' }
	}
}

pub fn (command &ParsedCommand) to_json() string {
	return command.serialize_json() or { panic(err) }
}
