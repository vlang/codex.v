module mcp

import serde_json

// Concrete expansions of serde_derive 1.0.228 ser.rs and de/struct_.rs.
// Fields retain source order, aliases, defaults, omission, and duplicate checks.
// The shared raw JSON adapter validates full syntax first; its malformed-input
// diagnostic precedence/source-position limitation remains a dependency boundary.

pub fn (value &McpResourceOriginCheckpoint) serialize_json() !string {
	mut fields := []string{}
	fields << '"origins":' + serialize_origins(&value.origins)!
	fields << '"turns":' + serialize_strings(&value.turns)
	if item := value.current_turn_id {
		fields << '"current_turn_id":' + serde_json.quote_string(&item)
	}
	return '{' + fields.join(',') + '}'
}

pub fn (value &McpResourceOriginCheckpoint) to_json() string {
	return value.serialize_json() or { panic(err) }
}

pub fn McpResourceOriginCheckpoint.deserialize_json(input &string) !McpResourceOriginCheckpoint {
	validate_utf8(input)!
	value := serde_json.raw_json_value(input)!
	if value.text.starts_with('[') {
		sequence := value.sequence_values()!
		mut origins := []McpResourceOrigin{}
		if sequence.len <= 0 {
			return error('invalid length 0, expected struct McpResourceOriginCheckpoint with 3 elements')
		}
		if sequence.len > 0 {
			origins = deserialize_origins((&sequence[0]))!
		}
		mut turns := []string{}
		if sequence.len <= 1 {
			return error('invalid length 1, expected struct McpResourceOriginCheckpoint with 3 elements')
		}
		if sequence.len > 1 {
			turns = deserialize_strings((&sequence[1]))!
		}
		mut current_turn_id := ?string(none)
		if sequence.len > 2 {
			if sequence[2].text != 'null' { current_turn_id = deserialize_string((&sequence[2]))! }
		}
		if sequence.len > 3 { return error('trailing characters') }
		return McpResourceOriginCheckpoint{ origins: origins, turns: turns, current_turn_id: current_turn_id }
	}
	if !value.text.starts_with('{') {
		return error('invalid type: ${value.unexpected()}, expected struct McpResourceOriginCheckpoint')
	}
	fields := value.object_fields()!
	mut origins := []McpResourceOrigin{}
	mut origins_seen := false
	mut turns := []string{}
	mut turns_seen := false
	mut current_turn_id := ?string(none)
	mut current_turn_id_seen := false
	for index in 0 .. fields.len {
		field := &fields[index]
		match field.name {
			'origins' {
				if origins_seen { return error('duplicate field `origins`') }
				origins = deserialize_origins((&field.value))!
				origins_seen = true
			}
			'turns' {
				if turns_seen { return error('duplicate field `turns`') }
				turns = deserialize_strings((&field.value))!
				turns_seen = true
			}
			'current_turn_id' {
				if current_turn_id_seen { return error('duplicate field `current_turn_id`') }
				if field.value.text != 'null' {
					current_turn_id = deserialize_string((&field.value))!
				}
				current_turn_id_seen = true
			}
			else {}
		}
	}
	if !origins_seen { return error('missing field `origins`') }
	if !turns_seen { return error('missing field `turns`') }
	return McpResourceOriginCheckpoint{ origins: origins, turns: turns, current_turn_id: current_turn_id }
}

pub fn (value &McpResourceOrigin) serialize_json() !string {
	mut fields := []string{}
	fields << '"call_id":' + serde_json.quote_string(&value.call_id)
	if item := value.turn_id {
		fields << '"turn_id":' + serde_json.quote_string(&item)
	}
	fields << '"tool":' + serde_json.quote_string(&value.tool)
	fields << '"connector_id":' + serde_json.quote_string(&value.connector_id)
	if item := value.link_id {
		fields << '"link_id":' + serde_json.quote_string(&item)
	}
	fields << '"uri":' + serde_json.quote_string(&value.uri)
	if value.ambiguous_account { fields << '"ambiguous_account":' + value.ambiguous_account.str() }
	return '{' + fields.join(',') + '}'
}

pub fn (value &McpResourceOrigin) to_json() string {
	return value.serialize_json() or { panic(err) }
}

pub fn McpResourceOrigin.deserialize_json(input &string) !McpResourceOrigin {
	validate_utf8(input)!
	value := serde_json.raw_json_value(input)!
	if value.text.starts_with('[') {
		sequence := value.sequence_values()!
		mut call_id := ''
		if sequence.len <= 0 {
			return error('invalid length 0, expected struct McpResourceOrigin with 7 elements')
		}
		if sequence.len > 0 {
			call_id = deserialize_string((&sequence[0]))!
		}
		mut turn_id := ?string(none)
		if sequence.len > 1 {
			if sequence[1].text != 'null' { turn_id = deserialize_string((&sequence[1]))! }
		}
		mut tool := ''
		if sequence.len <= 2 {
			return error('invalid length 2, expected struct McpResourceOrigin with 7 elements')
		}
		if sequence.len > 2 {
			tool = deserialize_string((&sequence[2]))!
		}
		mut connector_id := ''
		if sequence.len <= 3 {
			return error('invalid length 3, expected struct McpResourceOrigin with 7 elements')
		}
		if sequence.len > 3 {
			connector_id = deserialize_string((&sequence[3]))!
		}
		mut link_id := ?string(none)
		if sequence.len > 4 {
			if sequence[4].text != 'null' { link_id = deserialize_string((&sequence[4]))! }
		}
		mut uri := ''
		if sequence.len <= 5 {
			return error('invalid length 5, expected struct McpResourceOrigin with 7 elements')
		}
		if sequence.len > 5 {
			uri = deserialize_string((&sequence[5]))!
		}
		mut ambiguous_account := false
		if sequence.len > 6 {
			ambiguous_account = deserialize_bool((&sequence[6]))!
		}
		if sequence.len > 7 { return error('trailing characters') }
		return McpResourceOrigin{ call_id: call_id, turn_id: turn_id, tool: tool, connector_id: connector_id, link_id: link_id, uri: uri, ambiguous_account: ambiguous_account }
	}
	if !value.text.starts_with('{') {
		return error('invalid type: ${value.unexpected()}, expected struct McpResourceOrigin')
	}
	fields := value.object_fields()!
	mut call_id := ''
	mut call_id_seen := false
	mut turn_id := ?string(none)
	mut turn_id_seen := false
	mut tool := ''
	mut tool_seen := false
	mut connector_id := ''
	mut connector_id_seen := false
	mut link_id := ?string(none)
	mut link_id_seen := false
	mut uri := ''
	mut uri_seen := false
	mut ambiguous_account := false
	mut ambiguous_account_seen := false
	for index in 0 .. fields.len {
		field := &fields[index]
		match field.name {
			'call_id' {
				if call_id_seen { return error('duplicate field `call_id`') }
				call_id = deserialize_string((&field.value))!
				call_id_seen = true
			}
			'turn_id' {
				if turn_id_seen { return error('duplicate field `turn_id`') }
				if field.value.text != 'null' { turn_id = deserialize_string((&field.value))! }
				turn_id_seen = true
			}
			'tool' {
				if tool_seen { return error('duplicate field `tool`') }
				tool = deserialize_string((&field.value))!
				tool_seen = true
			}
			'connector_id' {
				if connector_id_seen { return error('duplicate field `connector_id`') }
				connector_id = deserialize_string((&field.value))!
				connector_id_seen = true
			}
			'link_id' {
				if link_id_seen { return error('duplicate field `link_id`') }
				if field.value.text != 'null' { link_id = deserialize_string((&field.value))! }
				link_id_seen = true
			}
			'uri' {
				if uri_seen { return error('duplicate field `uri`') }
				uri = deserialize_string((&field.value))!
				uri_seen = true
			}
			'ambiguous_account' {
				if ambiguous_account_seen { return error('duplicate field `ambiguous_account`') }
				ambiguous_account = deserialize_bool((&field.value))!
				ambiguous_account_seen = true
			}
			else {}
		}
	}
	if !call_id_seen { return error('missing field `call_id`') }
	if !tool_seen { return error('missing field `tool`') }
	if !connector_id_seen { return error('missing field `connector_id`') }
	if !uri_seen { return error('missing field `uri`') }
	return McpResourceOrigin{ call_id: call_id, turn_id: turn_id, tool: tool, connector_id: connector_id, link_id: link_id, uri: uri, ambiguous_account: ambiguous_account }
}

pub fn (value &McpServerInfo) serialize_json() !string {
	mut fields := []string{}
	fields << '"name":' + serde_json.quote_string(&value.name)
	if item := value.title {
		fields << '"title":' + serde_json.quote_string(&item)
	} else {
		fields << '"title":null'
	}
	fields << '"version":' + serde_json.quote_string(&value.version)
	if item := value.description {
		fields << '"description":' + serde_json.quote_string(&item)
	} else {
		fields << '"description":null'
	}
	if item := value.icons {
		fields << '"icons":' + serialize_json_values(&item)!
	} else {
		fields << '"icons":null'
	}
	if item := value.website_url {
		fields << '"websiteUrl":' + serde_json.quote_string(&item)
	} else {
		fields << '"websiteUrl":null'
	}
	return '{' + fields.join(',') + '}'
}

pub fn (value &McpServerInfo) to_json() string {
	return value.serialize_json() or { panic(err) }
}

pub fn McpServerInfo.deserialize_json(input &string) !McpServerInfo {
	validate_utf8(input)!
	value := serde_json.raw_json_value(input)!
	if value.text.starts_with('[') {
		sequence := value.sequence_values()!
		mut name := ''
		if sequence.len <= 0 {
			return error('invalid length 0, expected struct McpServerInfo with 6 elements')
		}
		if sequence.len > 0 {
			name = deserialize_string((&sequence[0]))!
		}
		mut title := ?string(none)
		if sequence.len <= 1 {
			return error('invalid length 1, expected struct McpServerInfo with 6 elements')
		}
		if sequence.len > 1 {
			if sequence[1].text != 'null' { title = deserialize_string((&sequence[1]))! }
		}
		mut version := ''
		if sequence.len <= 2 {
			return error('invalid length 2, expected struct McpServerInfo with 6 elements')
		}
		if sequence.len > 2 {
			version = deserialize_string((&sequence[2]))!
		}
		mut description := ?string(none)
		if sequence.len <= 3 {
			return error('invalid length 3, expected struct McpServerInfo with 6 elements')
		}
		if sequence.len > 3 {
			if sequence[3].text != 'null' { description = deserialize_string((&sequence[3]))! }
		}
		mut icons := ?[]serde_json.Value(none)
		if sequence.len <= 4 {
			return error('invalid length 4, expected struct McpServerInfo with 6 elements')
		}
		if sequence.len > 4 {
			if sequence[4].text != 'null' { icons = deserialize_json_values((&sequence[4]))! }
		}
		mut website_url := ?string(none)
		if sequence.len <= 5 {
			return error('invalid length 5, expected struct McpServerInfo with 6 elements')
		}
		if sequence.len > 5 {
			if sequence[5].text != 'null' { website_url = deserialize_string((&sequence[5]))! }
		}
		if sequence.len > 6 { return error('trailing characters') }
		return McpServerInfo{ name: name, title: title, version: version, description: description, icons: icons, website_url: website_url }
	}
	if !value.text.starts_with('{') {
		return error('invalid type: ${value.unexpected()}, expected struct McpServerInfo')
	}
	fields := value.object_fields()!
	mut name := ''
	mut name_seen := false
	mut title := ?string(none)
	mut title_seen := false
	mut version := ''
	mut version_seen := false
	mut description := ?string(none)
	mut description_seen := false
	mut icons := ?[]serde_json.Value(none)
	mut icons_seen := false
	mut website_url := ?string(none)
	mut website_url_seen := false
	for index in 0 .. fields.len {
		field := &fields[index]
		match field.name {
			'name' {
				if name_seen { return error('duplicate field `name`') }
				name = deserialize_string((&field.value))!
				name_seen = true
			}
			'title' {
				if title_seen { return error('duplicate field `title`') }
				if field.value.text != 'null' { title = deserialize_string((&field.value))! }
				title_seen = true
			}
			'version' {
				if version_seen { return error('duplicate field `version`') }
				version = deserialize_string((&field.value))!
				version_seen = true
			}
			'description' {
				if description_seen { return error('duplicate field `description`') }
				if field.value.text != 'null' { description = deserialize_string((&field.value))! }
				description_seen = true
			}
			'icons' {
				if icons_seen { return error('duplicate field `icons`') }
				if field.value.text != 'null' { icons = deserialize_json_values((&field.value))! }
				icons_seen = true
			}
			'websiteUrl' {
				if website_url_seen { return error('duplicate field `websiteUrl`') }
				if field.value.text != 'null' { website_url = deserialize_string((&field.value))! }
				website_url_seen = true
			}
			else {}
		}
	}
	if !name_seen { return error('missing field `name`') }
	if !version_seen { return error('missing field `version`') }
	return McpServerInfo{ name: name, title: title, version: version, description: description, icons: icons, website_url: website_url }
}

pub fn (value &Tool) serialize_json() !string {
	mut fields := []string{}
	fields << '"name":' + serde_json.quote_string(&value.name)
	if item := value.title {
		fields << '"title":' + serde_json.quote_string(&item)
	}
	if item := value.description {
		fields << '"description":' + serde_json.quote_string(&item)
	}
	fields << '"inputSchema":' + value.input_schema.serialize_json()!
	if item := value.output_schema {
		fields << '"outputSchema":' + item.serialize_json()!
	}
	if item := value.annotations {
		fields << '"annotations":' + item.serialize_json()!
	}
	if item := value.icons {
		fields << '"icons":' + serialize_json_values(&item)!
	}
	if item := value.meta {
		fields << '"_meta":' + item.serialize_json()!
	}
	return '{' + fields.join(',') + '}'
}

pub fn (value &Tool) to_json() string {
	return value.serialize_json() or { panic(err) }
}

pub fn Tool.deserialize_json(input &string) !Tool {
	validate_utf8(input)!
	value := serde_json.raw_json_value(input)!
	if value.text.starts_with('[') {
		sequence := value.sequence_values()!
		mut name := ''
		if sequence.len <= 0 {
			return error('invalid length 0, expected struct Tool with 8 elements')
		}
		if sequence.len > 0 {
			name = deserialize_string((&sequence[0]))!
		}
		mut title := ?string(none)
		if sequence.len > 1 {
			if sequence[1].text != 'null' { title = deserialize_string((&sequence[1]))! }
		}
		mut description := ?string(none)
		if sequence.len > 2 {
			if sequence[2].text != 'null' { description = deserialize_string((&sequence[2]))! }
		}
		mut input_schema := serde_json.Value{}
		if sequence.len <= 3 {
			return error('invalid length 3, expected struct Tool with 8 elements')
		}
		if sequence.len > 3 {
			input_schema = serde_json.from_str(&(&sequence[3]).text)!
		}
		mut output_schema := ?serde_json.Value(none)
		if sequence.len > 4 {
			if sequence[4].text != 'null' {
				output_schema = serde_json.from_str(&(&sequence[4]).text)!
			}
		}
		mut annotations := ?serde_json.Value(none)
		if sequence.len > 5 {
			if sequence[5].text != 'null' {
				annotations = serde_json.from_str(&(&sequence[5]).text)!
			}
		}
		mut icons := ?[]serde_json.Value(none)
		if sequence.len > 6 {
			if sequence[6].text != 'null' { icons = deserialize_json_values((&sequence[6]))! }
		}
		mut meta := ?serde_json.Value(none)
		if sequence.len > 7 {
			if sequence[7].text != 'null' { meta = serde_json.from_str(&(&sequence[7]).text)! }
		}
		if sequence.len > 8 { return error('trailing characters') }
		return Tool{ name: name, title: title, description: description, input_schema: input_schema, output_schema: output_schema, annotations: annotations, icons: icons, meta: meta }
	}
	if !value.text.starts_with('{') {
		return error('invalid type: ${value.unexpected()}, expected struct Tool')
	}
	fields := value.object_fields()!
	mut name := ''
	mut name_seen := false
	mut title := ?string(none)
	mut title_seen := false
	mut description := ?string(none)
	mut description_seen := false
	mut input_schema := serde_json.Value{}
	mut input_schema_seen := false
	mut output_schema := ?serde_json.Value(none)
	mut output_schema_seen := false
	mut annotations := ?serde_json.Value(none)
	mut annotations_seen := false
	mut icons := ?[]serde_json.Value(none)
	mut icons_seen := false
	mut meta := ?serde_json.Value(none)
	mut meta_seen := false
	for index in 0 .. fields.len {
		field := &fields[index]
		match field.name {
			'name' {
				if name_seen { return error('duplicate field `name`') }
				name = deserialize_string((&field.value))!
				name_seen = true
			}
			'title' {
				if title_seen { return error('duplicate field `title`') }
				if field.value.text != 'null' { title = deserialize_string((&field.value))! }
				title_seen = true
			}
			'description' {
				if description_seen { return error('duplicate field `description`') }
				if field.value.text != 'null' { description = deserialize_string((&field.value))! }
				description_seen = true
			}
			'inputSchema' {
				if input_schema_seen { return error('duplicate field `inputSchema`') }
				input_schema = serde_json.from_str(&(&field.value).text)!
				input_schema_seen = true
			}
			'outputSchema' {
				if output_schema_seen { return error('duplicate field `outputSchema`') }
				if field.value.text != 'null' {
					output_schema = serde_json.from_str(&(&field.value).text)!
				}
				output_schema_seen = true
			}
			'annotations' {
				if annotations_seen { return error('duplicate field `annotations`') }
				if field.value.text != 'null' {
					annotations = serde_json.from_str(&(&field.value).text)!
				}
				annotations_seen = true
			}
			'icons' {
				if icons_seen { return error('duplicate field `icons`') }
				if field.value.text != 'null' { icons = deserialize_json_values((&field.value))! }
				icons_seen = true
			}
			'_meta' {
				if meta_seen { return error('duplicate field `_meta`') }
				if field.value.text != 'null' { meta = serde_json.from_str(&(&field.value).text)! }
				meta_seen = true
			}
			else {}
		}
	}
	if !name_seen { return error('missing field `name`') }
	if !input_schema_seen { return error('missing field `inputSchema`') }
	return Tool{ name: name, title: title, description: description, input_schema: input_schema, output_schema: output_schema, annotations: annotations, icons: icons, meta: meta }
}

pub fn (value &Resource) serialize_json() !string {
	mut fields := []string{}
	if item := value.annotations {
		fields << '"annotations":' + item.serialize_json()!
	}
	if item := value.description {
		fields << '"description":' + serde_json.quote_string(&item)
	}
	if item := value.mime_type {
		fields << '"mimeType":' + serde_json.quote_string(&item)
	}
	fields << '"name":' + serde_json.quote_string(&value.name)
	if item := value.size {
		fields << '"size":' + item.str()
	}
	if item := value.title {
		fields << '"title":' + serde_json.quote_string(&item)
	}
	fields << '"uri":' + serde_json.quote_string(&value.uri)
	if item := value.icons {
		fields << '"icons":' + serialize_json_values(&item)!
	}
	if item := value.meta {
		fields << '"_meta":' + item.serialize_json()!
	}
	return '{' + fields.join(',') + '}'
}

pub fn (value &Resource) to_json() string {
	return value.serialize_json() or { panic(err) }
}

pub fn Resource.deserialize_json(input &string) !Resource {
	validate_utf8(input)!
	value := serde_json.raw_json_value(input)!
	if value.text.starts_with('[') {
		sequence := value.sequence_values()!
		mut annotations := ?serde_json.Value(none)
		if sequence.len > 0 {
			if sequence[0].text != 'null' {
				annotations = serde_json.from_str(&(&sequence[0]).text)!
			}
		}
		mut description := ?string(none)
		if sequence.len > 1 {
			if sequence[1].text != 'null' { description = deserialize_string((&sequence[1]))! }
		}
		mut mime_type := ?string(none)
		if sequence.len > 2 {
			if sequence[2].text != 'null' { mime_type = deserialize_string((&sequence[2]))! }
		}
		mut name := ''
		if sequence.len <= 3 {
			return error('invalid length 3, expected struct Resource with 9 elements')
		}
		if sequence.len > 3 {
			name = deserialize_string((&sequence[3]))!
		}
		mut size := ?i64(none)
		if sequence.len > 4 {
			if sequence[4].text != 'null' {
				size = serde_json.deserialize_i64(&(&sequence[4]).text)!
			}
		}
		mut title := ?string(none)
		if sequence.len > 5 {
			if sequence[5].text != 'null' { title = deserialize_string((&sequence[5]))! }
		}
		mut uri := ''
		if sequence.len <= 6 {
			return error('invalid length 6, expected struct Resource with 9 elements')
		}
		if sequence.len > 6 {
			uri = deserialize_string((&sequence[6]))!
		}
		mut icons := ?[]serde_json.Value(none)
		if sequence.len > 7 {
			if sequence[7].text != 'null' { icons = deserialize_json_values((&sequence[7]))! }
		}
		mut meta := ?serde_json.Value(none)
		if sequence.len > 8 {
			if sequence[8].text != 'null' { meta = serde_json.from_str(&(&sequence[8]).text)! }
		}
		if sequence.len > 9 { return error('trailing characters') }
		return Resource{ annotations: annotations, description: description, mime_type: mime_type, name: name, size: size, title: title, uri: uri, icons: icons, meta: meta }
	}
	if !value.text.starts_with('{') {
		return error('invalid type: ${value.unexpected()}, expected struct Resource')
	}
	fields := value.object_fields()!
	mut annotations := ?serde_json.Value(none)
	mut annotations_seen := false
	mut description := ?string(none)
	mut description_seen := false
	mut mime_type := ?string(none)
	mut mime_type_seen := false
	mut name := ''
	mut name_seen := false
	mut size := ?i64(none)
	mut size_seen := false
	mut title := ?string(none)
	mut title_seen := false
	mut uri := ''
	mut uri_seen := false
	mut icons := ?[]serde_json.Value(none)
	mut icons_seen := false
	mut meta := ?serde_json.Value(none)
	mut meta_seen := false
	for index in 0 .. fields.len {
		field := &fields[index]
		match field.name {
			'annotations' {
				if annotations_seen { return error('duplicate field `annotations`') }
				if field.value.text != 'null' {
					annotations = serde_json.from_str(&(&field.value).text)!
				}
				annotations_seen = true
			}
			'description' {
				if description_seen { return error('duplicate field `description`') }
				if field.value.text != 'null' { description = deserialize_string((&field.value))! }
				description_seen = true
			}
			'mimeType' {
				if mime_type_seen { return error('duplicate field `mimeType`') }
				if field.value.text != 'null' { mime_type = deserialize_string((&field.value))! }
				mime_type_seen = true
			}
			'name' {
				if name_seen { return error('duplicate field `name`') }
				name = deserialize_string((&field.value))!
				name_seen = true
			}
			'size' {
				if size_seen { return error('duplicate field `size`') }
				if field.value.text != 'null' {
					size = serde_json.deserialize_i64(&(&field.value).text)!
				}
				size_seen = true
			}
			'title' {
				if title_seen { return error('duplicate field `title`') }
				if field.value.text != 'null' { title = deserialize_string((&field.value))! }
				title_seen = true
			}
			'uri' {
				if uri_seen { return error('duplicate field `uri`') }
				uri = deserialize_string((&field.value))!
				uri_seen = true
			}
			'icons' {
				if icons_seen { return error('duplicate field `icons`') }
				if field.value.text != 'null' { icons = deserialize_json_values((&field.value))! }
				icons_seen = true
			}
			'_meta' {
				if meta_seen { return error('duplicate field `_meta`') }
				if field.value.text != 'null' { meta = serde_json.from_str(&(&field.value).text)! }
				meta_seen = true
			}
			else {}
		}
	}
	if !name_seen { return error('missing field `name`') }
	if !uri_seen { return error('missing field `uri`') }
	return Resource{ annotations: annotations, description: description, mime_type: mime_type, name: name, size: size, title: title, uri: uri, icons: icons, meta: meta }
}

pub fn (value &ResourceContentText) serialize_json() !string {
	mut fields := []string{}
	fields << '"uri":' + serde_json.quote_string(&value.uri)
	if item := value.mime_type {
		fields << '"mimeType":' + serde_json.quote_string(&item)
	}
	fields << '"text":' + serde_json.quote_string(&value.text)
	if item := value.meta {
		fields << '"_meta":' + item.serialize_json()!
	}
	return '{' + fields.join(',') + '}'
}

pub fn (value &ResourceContentText) to_json() string {
	return value.serialize_json() or { panic(err) }
}

pub fn ResourceContentText.deserialize_json(input &string) !ResourceContentText {
	validate_utf8(input)!
	value := serde_json.raw_json_value(input)!
	if !value.text.starts_with('{') {
		return error('invalid type: ${value.unexpected()}, expected struct ResourceContentText')
	}
	fields := value.object_fields()!
	mut uri := ''
	mut uri_seen := false
	mut mime_type := ?string(none)
	mut mime_type_seen := false
	mut text := ''
	mut text_seen := false
	mut meta := ?serde_json.Value(none)
	mut meta_seen := false
	for index in 0 .. fields.len {
		field := &fields[index]
		match field.name {
			'uri' {
				if uri_seen { return error('duplicate field `uri`') }
				uri = deserialize_string((&field.value))!
				uri_seen = true
			}
			'mimeType' {
				if mime_type_seen { return error('duplicate field `mimeType`') }
				if field.value.text != 'null' { mime_type = deserialize_string((&field.value))! }
				mime_type_seen = true
			}
			'text' {
				if text_seen { return error('duplicate field `text`') }
				text = deserialize_string((&field.value))!
				text_seen = true
			}
			'_meta' {
				if meta_seen { return error('duplicate field `_meta`') }
				if field.value.text != 'null' { meta = serde_json.from_str(&(&field.value).text)! }
				meta_seen = true
			}
			else {}
		}
	}
	if !uri_seen { return error('missing field `uri`') }
	if !text_seen { return error('missing field `text`') }
	return ResourceContentText{ uri: uri, mime_type: mime_type, text: text, meta: meta }
}

pub fn (value &ResourceContentBlob) serialize_json() !string {
	mut fields := []string{}
	fields << '"uri":' + serde_json.quote_string(&value.uri)
	if item := value.mime_type {
		fields << '"mimeType":' + serde_json.quote_string(&item)
	}
	fields << '"blob":' + serde_json.quote_string(&value.blob)
	if item := value.meta {
		fields << '"_meta":' + item.serialize_json()!
	}
	return '{' + fields.join(',') + '}'
}

pub fn (value &ResourceContentBlob) to_json() string {
	return value.serialize_json() or { panic(err) }
}

pub fn ResourceContentBlob.deserialize_json(input &string) !ResourceContentBlob {
	validate_utf8(input)!
	value := serde_json.raw_json_value(input)!
	if !value.text.starts_with('{') {
		return error('invalid type: ${value.unexpected()}, expected struct ResourceContentBlob')
	}
	fields := value.object_fields()!
	mut uri := ''
	mut uri_seen := false
	mut mime_type := ?string(none)
	mut mime_type_seen := false
	mut blob := ''
	mut blob_seen := false
	mut meta := ?serde_json.Value(none)
	mut meta_seen := false
	for index in 0 .. fields.len {
		field := &fields[index]
		match field.name {
			'uri' {
				if uri_seen { return error('duplicate field `uri`') }
				uri = deserialize_string((&field.value))!
				uri_seen = true
			}
			'mimeType' {
				if mime_type_seen { return error('duplicate field `mimeType`') }
				if field.value.text != 'null' { mime_type = deserialize_string((&field.value))! }
				mime_type_seen = true
			}
			'blob' {
				if blob_seen { return error('duplicate field `blob`') }
				blob = deserialize_string((&field.value))!
				blob_seen = true
			}
			'_meta' {
				if meta_seen { return error('duplicate field `_meta`') }
				if field.value.text != 'null' { meta = serde_json.from_str(&(&field.value).text)! }
				meta_seen = true
			}
			else {}
		}
	}
	if !uri_seen { return error('missing field `uri`') }
	if !blob_seen { return error('missing field `blob`') }
	return ResourceContentBlob{ uri: uri, mime_type: mime_type, blob: blob, meta: meta }
}

pub fn (value &ResourceTemplate) serialize_json() !string {
	mut fields := []string{}
	if item := value.annotations {
		fields << '"annotations":' + item.serialize_json()!
	}
	fields << '"uriTemplate":' + serde_json.quote_string(&value.uri_template)
	fields << '"name":' + serde_json.quote_string(&value.name)
	if item := value.title {
		fields << '"title":' + serde_json.quote_string(&item)
	}
	if item := value.description {
		fields << '"description":' + serde_json.quote_string(&item)
	}
	if item := value.mime_type {
		fields << '"mimeType":' + serde_json.quote_string(&item)
	}
	return '{' + fields.join(',') + '}'
}

pub fn (value &ResourceTemplate) to_json() string {
	return value.serialize_json() or { panic(err) }
}

pub fn ResourceTemplate.deserialize_json(input &string) !ResourceTemplate {
	validate_utf8(input)!
	value := serde_json.raw_json_value(input)!
	if value.text.starts_with('[') {
		sequence := value.sequence_values()!
		mut annotations := ?serde_json.Value(none)
		if sequence.len > 0 {
			if sequence[0].text != 'null' {
				annotations = serde_json.from_str(&(&sequence[0]).text)!
			}
		}
		mut uri_template := ''
		if sequence.len <= 1 {
			return error('invalid length 1, expected struct ResourceTemplate with 6 elements')
		}
		if sequence.len > 1 {
			uri_template = deserialize_string((&sequence[1]))!
		}
		mut name := ''
		if sequence.len <= 2 {
			return error('invalid length 2, expected struct ResourceTemplate with 6 elements')
		}
		if sequence.len > 2 {
			name = deserialize_string((&sequence[2]))!
		}
		mut title := ?string(none)
		if sequence.len > 3 {
			if sequence[3].text != 'null' { title = deserialize_string((&sequence[3]))! }
		}
		mut description := ?string(none)
		if sequence.len > 4 {
			if sequence[4].text != 'null' { description = deserialize_string((&sequence[4]))! }
		}
		mut mime_type := ?string(none)
		if sequence.len > 5 {
			if sequence[5].text != 'null' { mime_type = deserialize_string((&sequence[5]))! }
		}
		if sequence.len > 6 { return error('trailing characters') }
		return ResourceTemplate{ annotations: annotations, uri_template: uri_template, name: name, title: title, description: description, mime_type: mime_type }
	}
	if !value.text.starts_with('{') {
		return error('invalid type: ${value.unexpected()}, expected struct ResourceTemplate')
	}
	fields := value.object_fields()!
	mut annotations := ?serde_json.Value(none)
	mut annotations_seen := false
	mut uri_template := ''
	mut uri_template_seen := false
	mut name := ''
	mut name_seen := false
	mut title := ?string(none)
	mut title_seen := false
	mut description := ?string(none)
	mut description_seen := false
	mut mime_type := ?string(none)
	mut mime_type_seen := false
	for index in 0 .. fields.len {
		field := &fields[index]
		match field.name {
			'annotations' {
				if annotations_seen { return error('duplicate field `annotations`') }
				if field.value.text != 'null' {
					annotations = serde_json.from_str(&(&field.value).text)!
				}
				annotations_seen = true
			}
			'uriTemplate' {
				if uri_template_seen { return error('duplicate field `uriTemplate`') }
				uri_template = deserialize_string((&field.value))!
				uri_template_seen = true
			}
			'name' {
				if name_seen { return error('duplicate field `name`') }
				name = deserialize_string((&field.value))!
				name_seen = true
			}
			'title' {
				if title_seen { return error('duplicate field `title`') }
				if field.value.text != 'null' { title = deserialize_string((&field.value))! }
				title_seen = true
			}
			'description' {
				if description_seen { return error('duplicate field `description`') }
				if field.value.text != 'null' { description = deserialize_string((&field.value))! }
				description_seen = true
			}
			'mimeType' {
				if mime_type_seen { return error('duplicate field `mimeType`') }
				if field.value.text != 'null' { mime_type = deserialize_string((&field.value))! }
				mime_type_seen = true
			}
			else {}
		}
	}
	if !uri_template_seen { return error('missing field `uriTemplate`') }
	if !name_seen { return error('missing field `name`') }
	return ResourceTemplate{ annotations: annotations, uri_template: uri_template, name: name, title: title, description: description, mime_type: mime_type }
}

pub fn (value &CallToolResult) serialize_json() !string {
	mut fields := []string{}
	fields << '"content":' + serialize_json_values(&value.content)!
	if item := value.structured_content {
		fields << '"structuredContent":' + item.serialize_json()!
	}
	if item := value.is_error {
		fields << '"isError":' + item.str()
	}
	if item := value.meta {
		fields << '"_meta":' + item.serialize_json()!
	}
	return '{' + fields.join(',') + '}'
}

pub fn (value &CallToolResult) to_json() string {
	return value.serialize_json() or { panic(err) }
}

pub fn CallToolResult.deserialize_json(input &string) !CallToolResult {
	validate_utf8(input)!
	value := serde_json.raw_json_value(input)!
	if value.text.starts_with('[') {
		sequence := value.sequence_values()!
		mut content := []serde_json.Value{}
		if sequence.len <= 0 {
			return error('invalid length 0, expected struct CallToolResult with 4 elements')
		}
		if sequence.len > 0 {
			content = deserialize_json_values((&sequence[0]))!
		}
		mut structured_content := ?serde_json.Value(none)
		if sequence.len > 1 {
			if sequence[1].text != 'null' {
				structured_content = serde_json.from_str(&(&sequence[1]).text)!
			}
		}
		mut is_error := ?bool(none)
		if sequence.len > 2 {
			if sequence[2].text != 'null' { is_error = deserialize_bool((&sequence[2]))! }
		}
		mut meta := ?serde_json.Value(none)
		if sequence.len > 3 {
			if sequence[3].text != 'null' { meta = serde_json.from_str(&(&sequence[3]).text)! }
		}
		if sequence.len > 4 { return error('trailing characters') }
		return CallToolResult{ content: content, structured_content: structured_content, is_error: is_error, meta: meta }
	}
	if !value.text.starts_with('{') {
		return error('invalid type: ${value.unexpected()}, expected struct CallToolResult')
	}
	fields := value.object_fields()!
	mut content := []serde_json.Value{}
	mut content_seen := false
	mut structured_content := ?serde_json.Value(none)
	mut structured_content_seen := false
	mut is_error := ?bool(none)
	mut is_error_seen := false
	mut meta := ?serde_json.Value(none)
	mut meta_seen := false
	for index in 0 .. fields.len {
		field := &fields[index]
		match field.name {
			'content' {
				if content_seen { return error('duplicate field `content`') }
				content = deserialize_json_values((&field.value))!
				content_seen = true
			}
			'structuredContent' {
				if structured_content_seen { return error('duplicate field `structuredContent`') }
				if field.value.text != 'null' {
					structured_content = serde_json.from_str(&(&field.value).text)!
				}
				structured_content_seen = true
			}
			'isError' {
				if is_error_seen { return error('duplicate field `isError`') }
				if field.value.text != 'null' { is_error = deserialize_bool((&field.value))! }
				is_error_seen = true
			}
			'_meta' {
				if meta_seen { return error('duplicate field `_meta`') }
				if field.value.text != 'null' { meta = serde_json.from_str(&(&field.value).text)! }
				meta_seen = true
			}
			else {}
		}
	}
	if !content_seen { return error('missing field `content`') }
	return CallToolResult{ content: content, structured_content: structured_content, is_error: is_error, meta: meta }
}
