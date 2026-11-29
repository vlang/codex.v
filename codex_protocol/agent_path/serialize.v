module agent_path

import serde_json

// Serde's #[serde(into = "String")] clones the borrowed newtype before the
// consuming conversion. quote_string performs that one owned string copy.
pub fn (path &AgentPath) serialize_json() !string {
	return serde_json.quote_string(&path.value)
}

// Adapter for the V json2 encoder used by existing parent protocol structs.
pub fn (path &AgentPath) to_json() string {
	return path.serialize_json() or { panic(err) }
}

// #[serde(try_from = "String")] first deserializes String, then validates it.
// Keep the error-capable typed API rather than a json2 ValueDecoder hook,
// whose signature cannot return validation errors.
pub fn AgentPath.deserialize_json(text &string) !AgentPath {
	value := serde_json.raw_json_value(text)!
	return AgentPath.try_from_string(value.string_owned()!)
}
