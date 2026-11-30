module mcp

import serde_json

// Concrete serde_derive map/sequence visitors for the three private adapter
// structs, using serde_json 1.0.149 Value::Deserializer consuming traversal.
// The public payload codecs intentionally do not accept these adapter aliases.

fn tool_serde_from_value(value serde_json.Value) !ToolSerde {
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
	array_length := if value.is_array() { value.array_len()! } else { 0 }
	variant := value.into_variant()
	match variant {
		serde_json.Map {
			mut entries := variant.into_iter()
			for {
				entry := entries.next() or { break }
				validate_utf8(&entry.key)!
				match entry.key {
					'name' {
						if name_seen { return error('duplicate field `name`') }
						name = owned_string(entry.value)!
						name_seen = true
					}
					'title' {
						if title_seen { return error('duplicate field `title`') }
						title = owned_optional_string(entry.value)!.value
						title_seen = true
					}
					'description' {
						if description_seen { return error('duplicate field `description`') }
						description = owned_optional_string(entry.value)!.value
						description_seen = true
					}
					'inputSchema', 'input_schema' {
						if input_schema_seen { return error('duplicate field `inputSchema`') }
						input_schema = entry.value
						input_schema_seen = true
					}
					'outputSchema', 'output_schema' {
						if output_schema_seen { return error('duplicate field `outputSchema`') }
						output_schema = owned_optional_json(entry.value)!.value
						output_schema_seen = true
					}
					'annotations' {
						if annotations_seen { return error('duplicate field `annotations`') }
						annotations = owned_optional_json(entry.value)!.value
						annotations_seen = true
					}
					'icons' {
						if icons_seen { return error('duplicate field `icons`') }
						icons = owned_optional_json_array(entry.value)!.value
						icons_seen = true
					}
					'_meta' {
						if meta_seen { return error('duplicate field `_meta`') }
						meta = owned_optional_json(entry.value)!.value
						meta_seen = true
					}
					else {}
				}
			}
		}
		serde_json.Array {
			mut entries := variant.into_iter()
			if item := entries.next() {
				name = owned_string(item)!
				name_seen = true
			} else {
				return error('invalid length 0, expected struct ToolSerde with 8 elements')
			}
			if item := entries.next() {
				title = owned_optional_string(item)!.value
				title_seen = true
			}
			if item := entries.next() {
				description = owned_optional_string(item)!.value
				description_seen = true
			}
			if item := entries.next() {
				input_schema = item
				input_schema_seen = true
			}
			if item := entries.next() {
				output_schema = owned_optional_json(item)!.value
				output_schema_seen = true
			}
			if item := entries.next() {
				annotations = owned_optional_json(item)!.value
				annotations_seen = true
			}
			if item := entries.next() {
				icons = owned_optional_json_array(item)!.value
				icons_seen = true
			}
			if item := entries.next() {
				meta = owned_optional_json(item)!.value
				meta_seen = true
			}
			if _ := entries.next() {
				return error('invalid length ${array_length}, expected fewer elements in array')
			}
		}
		else {
			return error('invalid type: ${variant_unexpected(&variant)}, expected struct ToolSerde')
		}
	}
	if !name_seen { return error('missing field `name`') }
	return ToolSerde{ name: name, title: title, description: description, input_schema: input_schema, output_schema: output_schema, annotations: annotations, icons: icons, meta: meta }
}

fn (value &ToolSerde) debug_fmt[F](mut formatter F) ! {
	type_name := 'ToolSerde'
	mut builder := formatter.debug_struct(&type_name)
	name_field := 'name'
	builder.field(&name_field, &value.name)
	title_field := 'title'
	title := BorrowedToolSerdeTitle{ owner: value }
	builder.field(&title_field, &title)
	description_field := 'description'
	description := BorrowedToolSerdeDescription{ owner: value }
	builder.field(&description_field, &description)
	input_schema_field := 'input_schema'
	builder.field(&input_schema_field, &value.input_schema)
	output_schema_field := 'output_schema'
	output_schema := BorrowedToolSerdeOutputSchema{ owner: value }
	builder.field(&output_schema_field, &output_schema)
	annotations_field := 'annotations'
	annotations := BorrowedToolSerdeAnnotations{ owner: value }
	builder.field(&annotations_field, &annotations)
	icons_field := 'icons'
	icons := BorrowedToolSerdeIcons{ owner: value }
	builder.field(&icons_field, &icons)
	meta_field := 'meta'
	meta := BorrowedToolSerdeMeta{ owner: value }
	builder.field(&meta_field, &meta)
	builder.finish()!
}

struct BorrowedToolSerdeTitle {
	owner &ToolSerde
}

struct BorrowedToolSerdeDescription {
	owner &ToolSerde
}

struct BorrowedToolSerdeOutputSchema {
	owner &ToolSerde
}

struct BorrowedToolSerdeAnnotations {
	owner &ToolSerde
}

struct BorrowedToolSerdeIcons {
	owner &ToolSerde
}

struct BorrowedToolSerdeMeta {
	owner &ToolSerde
}

fn resource_serde_from_value(value serde_json.Value) !ResourceSerde {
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
	array_length := if value.is_array() { value.array_len()! } else { 0 }
	variant := value.into_variant()
	match variant {
		serde_json.Map {
			mut entries := variant.into_iter()
			for {
				entry := entries.next() or { break }
				validate_utf8(&entry.key)!
				match entry.key {
					'annotations' {
						if annotations_seen { return error('duplicate field `annotations`') }
						annotations = owned_optional_json(entry.value)!.value
						annotations_seen = true
					}
					'description' {
						if description_seen { return error('duplicate field `description`') }
						description = owned_optional_string(entry.value)!.value
						description_seen = true
					}
					'mimeType', 'mime_type' {
						if mime_type_seen { return error('duplicate field `mimeType`') }
						mime_type = owned_optional_string(entry.value)!.value
						mime_type_seen = true
					}
					'name' {
						if name_seen { return error('duplicate field `name`') }
						name = owned_string(entry.value)!
						name_seen = true
					}
					'size' {
						if size_seen { return error('duplicate field `size`') }
						size = deserialize_lossy_opt_i64(&entry.value)!.value
						size_seen = true
					}
					'title' {
						if title_seen { return error('duplicate field `title`') }
						title = owned_optional_string(entry.value)!.value
						title_seen = true
					}
					'uri' {
						if uri_seen { return error('duplicate field `uri`') }
						uri = owned_string(entry.value)!
						uri_seen = true
					}
					'icons' {
						if icons_seen { return error('duplicate field `icons`') }
						icons = owned_optional_json_array(entry.value)!.value
						icons_seen = true
					}
					'_meta' {
						if meta_seen { return error('duplicate field `_meta`') }
						meta = owned_optional_json(entry.value)!.value
						meta_seen = true
					}
					else {}
				}
			}
		}
		serde_json.Array {
			mut entries := variant.into_iter()
			if item := entries.next() {
				annotations = owned_optional_json(item)!.value
				annotations_seen = true
			}
			if item := entries.next() {
				description = owned_optional_string(item)!.value
				description_seen = true
			}
			if item := entries.next() {
				mime_type = owned_optional_string(item)!.value
				mime_type_seen = true
			}
			if item := entries.next() {
				name = owned_string(item)!
				name_seen = true
			} else {
				return error('invalid length 3, expected struct ResourceSerde with 9 elements')
			}
			if item := entries.next() {
				size = deserialize_lossy_opt_i64(&item)!.value
				size_seen = true
			}
			if item := entries.next() {
				title = owned_optional_string(item)!.value
				title_seen = true
			}
			if item := entries.next() {
				uri = owned_string(item)!
				uri_seen = true
			} else {
				return error('invalid length 6, expected struct ResourceSerde with 9 elements')
			}
			if item := entries.next() {
				icons = owned_optional_json_array(item)!.value
				icons_seen = true
			}
			if item := entries.next() {
				meta = owned_optional_json(item)!.value
				meta_seen = true
			}
			if _ := entries.next() {
				return error('invalid length ${array_length}, expected fewer elements in array')
			}
		}
		else {
			return error('invalid type: ${variant_unexpected(&variant)}, expected struct ResourceSerde')
		}
	}
	if !name_seen { return error('missing field `name`') }
	if !uri_seen { return error('missing field `uri`') }
	return ResourceSerde{ annotations: annotations, description: description, mime_type: mime_type, name: name, size: size, title: title, uri: uri, icons: icons, meta: meta }
}

fn (value &ResourceSerde) debug_fmt[F](mut formatter F) ! {
	type_name := 'ResourceSerde'
	mut builder := formatter.debug_struct(&type_name)
	annotations_field := 'annotations'
	annotations := BorrowedResourceSerdeAnnotations{ owner: value }
	builder.field(&annotations_field, &annotations)
	description_field := 'description'
	description := BorrowedResourceSerdeDescription{ owner: value }
	builder.field(&description_field, &description)
	mime_type_field := 'mime_type'
	mime_type := BorrowedResourceSerdeMimeType{ owner: value }
	builder.field(&mime_type_field, &mime_type)
	name_field := 'name'
	builder.field(&name_field, &value.name)
	size_field := 'size'
	size := BorrowedResourceSerdeSize{ owner: value }
	builder.field(&size_field, &size)
	title_field := 'title'
	title := BorrowedResourceSerdeTitle{ owner: value }
	builder.field(&title_field, &title)
	uri_field := 'uri'
	builder.field(&uri_field, &value.uri)
	icons_field := 'icons'
	icons := BorrowedResourceSerdeIcons{ owner: value }
	builder.field(&icons_field, &icons)
	meta_field := 'meta'
	meta := BorrowedResourceSerdeMeta{ owner: value }
	builder.field(&meta_field, &meta)
	builder.finish()!
}

struct BorrowedResourceSerdeAnnotations {
	owner &ResourceSerde
}

struct BorrowedResourceSerdeDescription {
	owner &ResourceSerde
}

struct BorrowedResourceSerdeMimeType {
	owner &ResourceSerde
}

struct BorrowedResourceSerdeSize {
	owner &ResourceSerde
}

struct BorrowedResourceSerdeTitle {
	owner &ResourceSerde
}

struct BorrowedResourceSerdeIcons {
	owner &ResourceSerde
}

struct BorrowedResourceSerdeMeta {
	owner &ResourceSerde
}

fn resource_template_serde_from_value(value serde_json.Value) !ResourceTemplateSerde {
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
	array_length := if value.is_array() { value.array_len()! } else { 0 }
	variant := value.into_variant()
	match variant {
		serde_json.Map {
			mut entries := variant.into_iter()
			for {
				entry := entries.next() or { break }
				validate_utf8(&entry.key)!
				match entry.key {
					'annotations' {
						if annotations_seen { return error('duplicate field `annotations`') }
						annotations = owned_optional_json(entry.value)!.value
						annotations_seen = true
					}
					'uriTemplate', 'uri_template' {
						if uri_template_seen { return error('duplicate field `uriTemplate`') }
						uri_template = owned_string(entry.value)!
						uri_template_seen = true
					}
					'name' {
						if name_seen { return error('duplicate field `name`') }
						name = owned_string(entry.value)!
						name_seen = true
					}
					'title' {
						if title_seen { return error('duplicate field `title`') }
						title = owned_optional_string(entry.value)!.value
						title_seen = true
					}
					'description' {
						if description_seen { return error('duplicate field `description`') }
						description = owned_optional_string(entry.value)!.value
						description_seen = true
					}
					'mimeType', 'mime_type' {
						if mime_type_seen { return error('duplicate field `mimeType`') }
						mime_type = owned_optional_string(entry.value)!.value
						mime_type_seen = true
					}
					else {}
				}
			}
		}
		serde_json.Array {
			mut entries := variant.into_iter()
			if item := entries.next() {
				annotations = owned_optional_json(item)!.value
				annotations_seen = true
			}
			if item := entries.next() {
				uri_template = owned_string(item)!
				uri_template_seen = true
			} else {
				return error('invalid length 1, expected struct ResourceTemplateSerde with 6 elements')
			}
			if item := entries.next() {
				name = owned_string(item)!
				name_seen = true
			} else {
				return error('invalid length 2, expected struct ResourceTemplateSerde with 6 elements')
			}
			if item := entries.next() {
				title = owned_optional_string(item)!.value
				title_seen = true
			}
			if item := entries.next() {
				description = owned_optional_string(item)!.value
				description_seen = true
			}
			if item := entries.next() {
				mime_type = owned_optional_string(item)!.value
				mime_type_seen = true
			}
			if _ := entries.next() {
				return error('invalid length ${array_length}, expected fewer elements in array')
			}
		}
		else {
			return error('invalid type: ${variant_unexpected(&variant)}, expected struct ResourceTemplateSerde')
		}
	}
	if !uri_template_seen { return error('missing field `uriTemplate`') }
	if !name_seen { return error('missing field `name`') }
	return ResourceTemplateSerde{ annotations: annotations, uri_template: uri_template, name: name, title: title, description: description, mime_type: mime_type }
}

fn (value &ResourceTemplateSerde) debug_fmt[F](mut formatter F) ! {
	type_name := 'ResourceTemplateSerde'
	mut builder := formatter.debug_struct(&type_name)
	annotations_field := 'annotations'
	annotations := BorrowedResourceTemplateSerdeAnnotations{ owner: value }
	builder.field(&annotations_field, &annotations)
	uri_template_field := 'uri_template'
	builder.field(&uri_template_field, &value.uri_template)
	name_field := 'name'
	builder.field(&name_field, &value.name)
	title_field := 'title'
	title := BorrowedResourceTemplateSerdeTitle{ owner: value }
	builder.field(&title_field, &title)
	description_field := 'description'
	description := BorrowedResourceTemplateSerdeDescription{ owner: value }
	builder.field(&description_field, &description)
	mime_type_field := 'mime_type'
	mime_type := BorrowedResourceTemplateSerdeMimeType{ owner: value }
	builder.field(&mime_type_field, &mime_type)
	builder.finish()!
}

struct BorrowedResourceTemplateSerdeAnnotations {
	owner &ResourceTemplateSerde
}

struct BorrowedResourceTemplateSerdeTitle {
	owner &ResourceTemplateSerde
}

struct BorrowedResourceTemplateSerdeDescription {
	owner &ResourceTemplateSerde
}

struct BorrowedResourceTemplateSerdeMimeType {
	owner &ResourceTemplateSerde
}
