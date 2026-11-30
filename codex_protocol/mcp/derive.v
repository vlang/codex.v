module mcp

// Explicit Rust Clone/PartialEq/Eq and Debug derive expansions. JSON values
// delegate to their source owner. Options are borrowed through owner-retaining
// views because V cannot safely construct references to resource-bearing Options.

pub fn (value &McpResourceOriginCheckpoint) clone() McpResourceOriginCheckpoint {
	mut current_turn_id := ?string(none)
	if item := value.current_turn_id { current_turn_id = item.clone() }
	return McpResourceOriginCheckpoint{
		origins:         clone_origins(&value.origins)
		turns:           value.turns.clone()
		current_turn_id: current_turn_id
	}
}

pub fn (value &McpResourceOriginCheckpoint) == (other &McpResourceOriginCheckpoint) bool {
	if !(value.origins == other.origins) { return false }
	if !(value.turns == other.turns) { return false }
	if item := value.current_turn_id {
		if right := other.current_turn_id {
			if !(item == right) { return false }
		} else {
			return false
		}
	} else if other.current_turn_id != none {
		return false
	}
	return true
}

pub struct BorrowedMcpResourceOriginCheckpointCurrentTurnId {
pub:
	owner &McpResourceOriginCheckpoint
}

pub fn (value &McpResourceOriginCheckpoint) debug_fmt[F](mut formatter F) ! {
	type_name := 'McpResourceOriginCheckpoint'
	origins_field := 'origins'
	turns_field := 'turns'
	current_turn_id_field := 'current_turn_id'
	current_turn_id := BorrowedMcpResourceOriginCheckpointCurrentTurnId{ owner: value }
	formatter.debug_struct_field3_finish(&type_name, &origins_field, &value.origins, &turns_field, &value.turns, &current_turn_id_field, &current_turn_id)!
}

pub fn (value &McpResourceOrigin) clone() McpResourceOrigin {
	mut turn_id := ?string(none)
	if item := value.turn_id { turn_id = item.clone() }
	mut link_id := ?string(none)
	if item := value.link_id { link_id = item.clone() }
	return McpResourceOrigin{
		call_id:           value.call_id.clone()
		turn_id:           turn_id
		tool:              value.tool.clone()
		connector_id:      value.connector_id.clone()
		link_id:           link_id
		uri:               value.uri.clone()
		ambiguous_account: value.ambiguous_account
	}
}

pub fn (value &McpResourceOrigin) == (other &McpResourceOrigin) bool {
	if !(value.call_id == other.call_id) { return false }
	if item := value.turn_id {
		if right := other.turn_id {
			if !(item == right) { return false }
		} else {
			return false
		}
	} else if other.turn_id != none {
		return false
	}
	if !(value.tool == other.tool) { return false }
	if !(value.connector_id == other.connector_id) { return false }
	if item := value.link_id {
		if right := other.link_id {
			if !(item == right) { return false }
		} else {
			return false
		}
	} else if other.link_id != none {
		return false
	}
	if !(value.uri == other.uri) { return false }
	if !(value.ambiguous_account == other.ambiguous_account) { return false }
	return true
}

pub struct BorrowedMcpResourceOriginTurnId {
pub:
	owner &McpResourceOrigin
}

pub struct BorrowedMcpResourceOriginLinkId {
pub:
	owner &McpResourceOrigin
}

pub fn (value &McpResourceOrigin) debug_fmt[F](mut formatter F) ! {
	type_name := 'McpResourceOrigin'
	call_id_field := 'call_id'
	turn_id_field := 'turn_id'
	turn_id := BorrowedMcpResourceOriginTurnId{ owner: value }
	tool_field := 'tool'
	connector_id_field := 'connector_id'
	link_id_field := 'link_id'
	link_id := BorrowedMcpResourceOriginLinkId{ owner: value }
	uri_field := 'uri'
	ambiguous_account_field := 'ambiguous_account'
	mut builder := formatter.debug_struct(&type_name)
	builder.field(&call_id_field, &value.call_id)
	builder.field(&turn_id_field, &turn_id)
	builder.field(&tool_field, &value.tool)
	builder.field(&connector_id_field, &value.connector_id)
	builder.field(&link_id_field, &link_id)
	builder.field(&uri_field, &value.uri)
	builder.field(&ambiguous_account_field, &value.ambiguous_account)
	builder.finish()!
}

pub fn (value &McpServerInfo) clone() McpServerInfo {
	mut title := ?string(none)
	if item := value.title { title = item.clone() }
	mut description := ?string(none)
	if item := value.description { description = item.clone() }
	mut icons := ?[]serde_json.Value(none)
	if item := value.icons { icons = clone_json_values(&item) }
	mut website_url := ?string(none)
	if item := value.website_url { website_url = item.clone() }
	return McpServerInfo{
		name:        value.name.clone()
		title:       title
		version:     value.version.clone()
		description: description
		icons:       icons
		website_url: website_url
	}
}

pub fn (value &McpServerInfo) == (other &McpServerInfo) bool {
	if !(value.name == other.name) { return false }
	if item := value.title {
		if right := other.title {
			if !(item == right) { return false }
		} else {
			return false
		}
	} else if other.title != none {
		return false
	}
	if !(value.version == other.version) { return false }
	if item := value.description {
		if right := other.description {
			if !(item == right) { return false }
		} else {
			return false
		}
	} else if other.description != none {
		return false
	}
	if item := value.icons {
		if right := other.icons {
			if !(json_values_equal(&item, &right)) { return false }
		} else {
			return false
		}
	} else if other.icons != none {
		return false
	}
	if item := value.website_url {
		if right := other.website_url {
			if !(item == right) { return false }
		} else {
			return false
		}
	} else if other.website_url != none {
		return false
	}
	return true
}

pub struct BorrowedMcpServerInfoTitle {
pub:
	owner &McpServerInfo
}

pub struct BorrowedMcpServerInfoDescription {
pub:
	owner &McpServerInfo
}

pub struct BorrowedMcpServerInfoIcons {
pub:
	owner &McpServerInfo
}

pub struct BorrowedMcpServerInfoWebsiteUrl {
pub:
	owner &McpServerInfo
}

pub fn (value &McpServerInfo) debug_fmt[F](mut formatter F) ! {
	type_name := 'McpServerInfo'
	name_field := 'name'
	title_field := 'title'
	title := BorrowedMcpServerInfoTitle{ owner: value }
	version_field := 'version'
	description_field := 'description'
	description := BorrowedMcpServerInfoDescription{ owner: value }
	icons_field := 'icons'
	icons := BorrowedMcpServerInfoIcons{ owner: value }
	website_url_field := 'website_url'
	website_url := BorrowedMcpServerInfoWebsiteUrl{ owner: value }
	mut builder := formatter.debug_struct(&type_name)
	builder.field(&name_field, &value.name)
	builder.field(&title_field, &title)
	builder.field(&version_field, &value.version)
	builder.field(&description_field, &description)
	builder.field(&icons_field, &icons)
	builder.field(&website_url_field, &website_url)
	builder.finish()!
}

pub fn (value &Tool) clone() Tool {
	mut title := ?string(none)
	if item := value.title { title = item.clone() }
	mut description := ?string(none)
	if item := value.description { description = item.clone() }
	mut output_schema := ?serde_json.Value(none)
	if item := value.output_schema { output_schema = item.clone() }
	mut annotations := ?serde_json.Value(none)
	if item := value.annotations { annotations = item.clone() }
	mut icons := ?[]serde_json.Value(none)
	if item := value.icons { icons = clone_json_values(&item) }
	mut meta := ?serde_json.Value(none)
	if item := value.meta { meta = item.clone() }
	return Tool{
		name:          value.name.clone()
		title:         title
		description:   description
		input_schema:  value.input_schema.clone()
		output_schema: output_schema
		annotations:   annotations
		icons:         icons
		meta:          meta
	}
}

pub fn (value &Tool) == (other &Tool) bool {
	if !(value.name == other.name) { return false }
	if item := value.title {
		if right := other.title {
			if !(item == right) { return false }
		} else {
			return false
		}
	} else if other.title != none {
		return false
	}
	if item := value.description {
		if right := other.description {
			if !(item == right) { return false }
		} else {
			return false
		}
	} else if other.description != none {
		return false
	}
	if !(value.input_schema.equals(&other.input_schema)) { return false }
	if item := value.output_schema {
		if right := other.output_schema {
			if !(item.equals(&right)) { return false }
		} else {
			return false
		}
	} else if other.output_schema != none {
		return false
	}
	if item := value.annotations {
		if right := other.annotations {
			if !(item.equals(&right)) { return false }
		} else {
			return false
		}
	} else if other.annotations != none {
		return false
	}
	if item := value.icons {
		if right := other.icons {
			if !(json_values_equal(&item, &right)) { return false }
		} else {
			return false
		}
	} else if other.icons != none {
		return false
	}
	if item := value.meta {
		if right := other.meta {
			if !(item.equals(&right)) { return false }
		} else {
			return false
		}
	} else if other.meta != none {
		return false
	}
	return true
}

pub struct BorrowedToolTitle {
pub:
	owner &Tool
}

pub struct BorrowedToolDescription {
pub:
	owner &Tool
}

pub struct BorrowedToolOutputSchema {
pub:
	owner &Tool
}

pub struct BorrowedToolAnnotations {
pub:
	owner &Tool
}

pub struct BorrowedToolIcons {
pub:
	owner &Tool
}

pub struct BorrowedToolMeta {
pub:
	owner &Tool
}

pub fn (value &Tool) debug_fmt[F](mut formatter F) ! {
	type_name := 'Tool'
	name_field := 'name'
	title_field := 'title'
	title := BorrowedToolTitle{ owner: value }
	description_field := 'description'
	description := BorrowedToolDescription{ owner: value }
	input_schema_field := 'input_schema'
	output_schema_field := 'output_schema'
	output_schema := BorrowedToolOutputSchema{ owner: value }
	annotations_field := 'annotations'
	annotations := BorrowedToolAnnotations{ owner: value }
	icons_field := 'icons'
	icons := BorrowedToolIcons{ owner: value }
	meta_field := 'meta'
	meta := BorrowedToolMeta{ owner: value }
	mut builder := formatter.debug_struct(&type_name)
	builder.field(&name_field, &value.name)
	builder.field(&title_field, &title)
	builder.field(&description_field, &description)
	builder.field(&input_schema_field, &value.input_schema)
	builder.field(&output_schema_field, &output_schema)
	builder.field(&annotations_field, &annotations)
	builder.field(&icons_field, &icons)
	builder.field(&meta_field, &meta)
	builder.finish()!
}

pub fn (value &Resource) clone() Resource {
	mut annotations := ?serde_json.Value(none)
	if item := value.annotations { annotations = item.clone() }
	mut description := ?string(none)
	if item := value.description { description = item.clone() }
	mut mime_type := ?string(none)
	if item := value.mime_type { mime_type = item.clone() }
	mut size := ?i64(none)
	if item := value.size { size = item }
	mut title := ?string(none)
	if item := value.title { title = item.clone() }
	mut icons := ?[]serde_json.Value(none)
	if item := value.icons { icons = clone_json_values(&item) }
	mut meta := ?serde_json.Value(none)
	if item := value.meta { meta = item.clone() }
	return Resource{
		annotations: annotations
		description: description
		mime_type:   mime_type
		name:        value.name.clone()
		size:        size
		title:       title
		uri:         value.uri.clone()
		icons:       icons
		meta:        meta
	}
}

pub fn (value &Resource) == (other &Resource) bool {
	if item := value.annotations {
		if right := other.annotations {
			if !(item.equals(&right)) { return false }
		} else {
			return false
		}
	} else if other.annotations != none {
		return false
	}
	if item := value.description {
		if right := other.description {
			if !(item == right) { return false }
		} else {
			return false
		}
	} else if other.description != none {
		return false
	}
	if item := value.mime_type {
		if right := other.mime_type {
			if !(item == right) { return false }
		} else {
			return false
		}
	} else if other.mime_type != none {
		return false
	}
	if !(value.name == other.name) { return false }
	if item := value.size {
		if right := other.size {
			if !(item == right) { return false }
		} else {
			return false
		}
	} else if other.size != none {
		return false
	}
	if item := value.title {
		if right := other.title {
			if !(item == right) { return false }
		} else {
			return false
		}
	} else if other.title != none {
		return false
	}
	if !(value.uri == other.uri) { return false }
	if item := value.icons {
		if right := other.icons {
			if !(json_values_equal(&item, &right)) { return false }
		} else {
			return false
		}
	} else if other.icons != none {
		return false
	}
	if item := value.meta {
		if right := other.meta {
			if !(item.equals(&right)) { return false }
		} else {
			return false
		}
	} else if other.meta != none {
		return false
	}
	return true
}

pub struct BorrowedResourceAnnotations {
pub:
	owner &Resource
}

pub struct BorrowedResourceDescription {
pub:
	owner &Resource
}

pub struct BorrowedResourceMimeType {
pub:
	owner &Resource
}

pub struct BorrowedResourceSize {
pub:
	owner &Resource
}

pub struct BorrowedResourceTitle {
pub:
	owner &Resource
}

pub struct BorrowedResourceIcons {
pub:
	owner &Resource
}

pub struct BorrowedResourceMeta {
pub:
	owner &Resource
}

pub fn (value &Resource) debug_fmt[F](mut formatter F) ! {
	type_name := 'Resource'
	annotations_field := 'annotations'
	annotations := BorrowedResourceAnnotations{ owner: value }
	description_field := 'description'
	description := BorrowedResourceDescription{ owner: value }
	mime_type_field := 'mime_type'
	mime_type := BorrowedResourceMimeType{ owner: value }
	name_field := 'name'
	size_field := 'size'
	size := BorrowedResourceSize{ owner: value }
	title_field := 'title'
	title := BorrowedResourceTitle{ owner: value }
	uri_field := 'uri'
	icons_field := 'icons'
	icons := BorrowedResourceIcons{ owner: value }
	meta_field := 'meta'
	meta := BorrowedResourceMeta{ owner: value }
	mut builder := formatter.debug_struct(&type_name)
	builder.field(&annotations_field, &annotations)
	builder.field(&description_field, &description)
	builder.field(&mime_type_field, &mime_type)
	builder.field(&name_field, &value.name)
	builder.field(&size_field, &size)
	builder.field(&title_field, &title)
	builder.field(&uri_field, &value.uri)
	builder.field(&icons_field, &icons)
	builder.field(&meta_field, &meta)
	builder.finish()!
}

pub fn (value &ResourceContentText) clone() ResourceContentText {
	mut mime_type := ?string(none)
	if item := value.mime_type { mime_type = item.clone() }
	mut meta := ?serde_json.Value(none)
	if item := value.meta { meta = item.clone() }
	return ResourceContentText{
		uri:       value.uri.clone()
		mime_type: mime_type
		text:      value.text.clone()
		meta:      meta
	}
}

pub fn (value &ResourceContentText) equals(other &ResourceContentText) bool {
	if !(value.uri == other.uri) { return false }
	if item := value.mime_type {
		if right := other.mime_type {
			if !(item == right) { return false }
		} else {
			return false
		}
	} else if other.mime_type != none {
		return false
	}
	if !(value.text == other.text) { return false }
	if item := value.meta {
		if right := other.meta {
			if !(item.equals(&right)) { return false }
		} else {
			return false
		}
	} else if other.meta != none {
		return false
	}
	return true
}

pub struct BorrowedResourceContentTextMimeType {
pub:
	owner &ResourceContentText
}

pub struct BorrowedResourceContentTextMeta {
pub:
	owner &ResourceContentText
}

pub fn (value &ResourceContentText) debug_fmt[F](mut formatter F) ! {
	type_name := 'Text'
	uri_field := 'uri'
	mime_type_field := 'mime_type'
	mime_type := BorrowedResourceContentTextMimeType{ owner: value }
	text_field := 'text'
	meta_field := 'meta'
	meta := BorrowedResourceContentTextMeta{ owner: value }
	formatter.debug_struct_field4_finish(&type_name, &uri_field, &value.uri, &mime_type_field, &mime_type, &text_field, &value.text, &meta_field, &meta)!
}

pub fn (value &ResourceContentBlob) clone() ResourceContentBlob {
	mut mime_type := ?string(none)
	if item := value.mime_type { mime_type = item.clone() }
	mut meta := ?serde_json.Value(none)
	if item := value.meta { meta = item.clone() }
	return ResourceContentBlob{
		uri:       value.uri.clone()
		mime_type: mime_type
		blob:      value.blob.clone()
		meta:      meta
	}
}

pub fn (value &ResourceContentBlob) equals(other &ResourceContentBlob) bool {
	if !(value.uri == other.uri) { return false }
	if item := value.mime_type {
		if right := other.mime_type {
			if !(item == right) { return false }
		} else {
			return false
		}
	} else if other.mime_type != none {
		return false
	}
	if !(value.blob == other.blob) { return false }
	if item := value.meta {
		if right := other.meta {
			if !(item.equals(&right)) { return false }
		} else {
			return false
		}
	} else if other.meta != none {
		return false
	}
	return true
}

pub struct BorrowedResourceContentBlobMimeType {
pub:
	owner &ResourceContentBlob
}

pub struct BorrowedResourceContentBlobMeta {
pub:
	owner &ResourceContentBlob
}

pub fn (value &ResourceContentBlob) debug_fmt[F](mut formatter F) ! {
	type_name := 'Blob'
	uri_field := 'uri'
	mime_type_field := 'mime_type'
	mime_type := BorrowedResourceContentBlobMimeType{ owner: value }
	blob_field := 'blob'
	meta_field := 'meta'
	meta := BorrowedResourceContentBlobMeta{ owner: value }
	formatter.debug_struct_field4_finish(&type_name, &uri_field, &value.uri, &mime_type_field, &mime_type, &blob_field, &value.blob, &meta_field, &meta)!
}

pub fn (value &ResourceTemplate) clone() ResourceTemplate {
	mut annotations := ?serde_json.Value(none)
	if item := value.annotations { annotations = item.clone() }
	mut title := ?string(none)
	if item := value.title { title = item.clone() }
	mut description := ?string(none)
	if item := value.description { description = item.clone() }
	mut mime_type := ?string(none)
	if item := value.mime_type { mime_type = item.clone() }
	return ResourceTemplate{
		annotations:  annotations
		uri_template: value.uri_template.clone()
		name:         value.name.clone()
		title:        title
		description:  description
		mime_type:    mime_type
	}
}

pub fn (value &ResourceTemplate) == (other &ResourceTemplate) bool {
	if item := value.annotations {
		if right := other.annotations {
			if !(item.equals(&right)) { return false }
		} else {
			return false
		}
	} else if other.annotations != none {
		return false
	}
	if !(value.uri_template == other.uri_template) { return false }
	if !(value.name == other.name) { return false }
	if item := value.title {
		if right := other.title {
			if !(item == right) { return false }
		} else {
			return false
		}
	} else if other.title != none {
		return false
	}
	if item := value.description {
		if right := other.description {
			if !(item == right) { return false }
		} else {
			return false
		}
	} else if other.description != none {
		return false
	}
	if item := value.mime_type {
		if right := other.mime_type {
			if !(item == right) { return false }
		} else {
			return false
		}
	} else if other.mime_type != none {
		return false
	}
	return true
}

pub struct BorrowedResourceTemplateAnnotations {
pub:
	owner &ResourceTemplate
}

pub struct BorrowedResourceTemplateTitle {
pub:
	owner &ResourceTemplate
}

pub struct BorrowedResourceTemplateDescription {
pub:
	owner &ResourceTemplate
}

pub struct BorrowedResourceTemplateMimeType {
pub:
	owner &ResourceTemplate
}

pub fn (value &ResourceTemplate) debug_fmt[F](mut formatter F) ! {
	type_name := 'ResourceTemplate'
	annotations_field := 'annotations'
	annotations := BorrowedResourceTemplateAnnotations{ owner: value }
	uri_template_field := 'uri_template'
	name_field := 'name'
	title_field := 'title'
	title := BorrowedResourceTemplateTitle{ owner: value }
	description_field := 'description'
	description := BorrowedResourceTemplateDescription{ owner: value }
	mime_type_field := 'mime_type'
	mime_type := BorrowedResourceTemplateMimeType{ owner: value }
	mut builder := formatter.debug_struct(&type_name)
	builder.field(&annotations_field, &annotations)
	builder.field(&uri_template_field, &value.uri_template)
	builder.field(&name_field, &value.name)
	builder.field(&title_field, &title)
	builder.field(&description_field, &description)
	builder.field(&mime_type_field, &mime_type)
	builder.finish()!
}

pub fn (value &CallToolResult) clone() CallToolResult {
	mut structured_content := ?serde_json.Value(none)
	if item := value.structured_content { structured_content = item.clone() }
	mut is_error := ?bool(none)
	if item := value.is_error { is_error = item }
	mut meta := ?serde_json.Value(none)
	if item := value.meta { meta = item.clone() }
	return CallToolResult{
		content:            clone_json_values(&value.content)
		structured_content: structured_content
		is_error:           is_error
		meta:               meta
	}
}

pub fn (value &CallToolResult) == (other &CallToolResult) bool {
	if !(json_values_equal(&value.content, &other.content)) { return false }
	if item := value.structured_content {
		if right := other.structured_content {
			if !(item.equals(&right)) { return false }
		} else {
			return false
		}
	} else if other.structured_content != none {
		return false
	}
	if item := value.is_error {
		if right := other.is_error {
			if !(item == right) { return false }
		} else {
			return false
		}
	} else if other.is_error != none {
		return false
	}
	if item := value.meta {
		if right := other.meta {
			if !(item.equals(&right)) { return false }
		} else {
			return false
		}
	} else if other.meta != none {
		return false
	}
	return true
}

pub struct BorrowedCallToolResultStructuredContent {
pub:
	owner &CallToolResult
}

pub struct BorrowedCallToolResultIsError {
pub:
	owner &CallToolResult
}

pub struct BorrowedCallToolResultMeta {
pub:
	owner &CallToolResult
}

pub fn (value &CallToolResult) debug_fmt[F](mut formatter F) ! {
	type_name := 'CallToolResult'
	content_field := 'content'
	structured_content_field := 'structured_content'
	structured_content := BorrowedCallToolResultStructuredContent{ owner: value }
	is_error_field := 'is_error'
	is_error := BorrowedCallToolResultIsError{ owner: value }
	meta_field := 'meta'
	meta := BorrowedCallToolResultMeta{ owner: value }
	formatter.debug_struct_field4_finish(&type_name, &content_field, &value.content, &structured_content_field, &structured_content, &is_error_field, &is_error, &meta_field, &meta)!
}

pub fn (value &ResourceContentText) == (other &ResourceContentText) bool {
	return value.equals(other)
}

pub fn (value &ResourceContentBlob) == (other &ResourceContentBlob) bool {
	return value.equals(other)
}
