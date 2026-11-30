module mcp

import serde_json
import std_iter

// Types used when representing Model Context Protocol (MCP) values inside the
// Codex protocol.
//
// We intentionally keep these types TS/JSON-schema friendly (via ts-rs and
// schemars) so they can be embedded in Codex's own protocol structures.
// Translated from protocol/src/mcp.rs at Codex
// 8e694e955ae02ca737230a5468c55d5847074072. Runtime Serde derives are concrete V
// codecs. JsonSchema/TS declarations retain the source field metadata below;
// general schema and TypeScript generator runtimes are separate dependencies.

// Observed state of an MCP connection in a published thread runtime.
pub enum McpServerConnectionStatus {
	not_started
	starting
	connected
	authentication_required
	failed
	cancelled
	disabled
}

// Extension ID for OpenAI elicitation modes.
pub const openai_elicitation_extension_id = 'openai/elicitation'
// Extension ID for legacy OpenAI form elicitation.
pub const openai_form_extension_id = 'openai/form'
// Extension ID for standard MCP form elicitations that require user-entered input.
pub const openai_standard_form_input_extension_id = 'openai/standard-form-input'
// Extension ID for MCP App UI rendering.
pub const mcp_app_ui_extension_id = 'io.modelcontextprotocol/ui'
// Host-supplied confirmation-policy documents for Node REPL-backed actor calls.
pub const confirmation_policies_meta_key = 'openai/confirmation_policies'

// Returns whether a raw MCP server name identifies a Node REPL-backed server.
pub fn is_node_repl_backed_server(server &string) bool {
	return *server in ['node_repl', 'cua_repl']
}

// An owner-retaining Option<&str> view. V cannot safely construct &?string;
// this Copy-equivalent value retains the caller's shared string storage.
pub struct BorrowedNamespace {
pub:
	has_value bool
	value     &string = unsafe { nil }
}

// Recognizes Node REPL-backed tools in model-visible MCP namespaces or legacy
// flat tool names. An explicit namespace takes precedence over the tool name.
pub fn is_node_repl_backed_tool(name &string, namespace BorrowedNamespace) bool {
	// Keep the source's branch result until the owned V substring views leave
	// their scope. Returning from inside these scopes makes the ownership C
	// generator emit a second cleanup for those temporary strings.
	mut backed := false
	if namespace.has_value {
		// Rust strip_prefix/strip_suffix return borrowed substrings. V slices
		// are owned strings, so its equivalent temporary text owns the view.
		ns := if namespace.value.starts_with('mcp__') {
			(*namespace.value)[5..].clone()
		} else {
			namespace.value.clone()
		}
		server := if ns.ends_with('__') { ns[..ns.len - 2].clone() } else { ns.clone() }
		backed = is_node_repl_backed_server(&server)
	} else {
		stripped := if name.starts_with('mcp__') { (*name)[5..].clone() } else { name.clone() }
		if index := stripped.index('__') {
			server := stripped[..index]
			backed = is_node_repl_backed_server(&server)
		}
	}
	return backed
}

// Bounded app-resource provenance retained across a compaction checkpoint.
pub struct McpResourceOriginCheckpoint {
pub:
	origins []McpResourceOrigin
	turns   []string
	// serde(default, skip_serializing_if = Option::is_none)
	current_turn_id ?string
}

// The original app, account, tool, and URI that authorize one widget read.
pub struct McpResourceOrigin {
pub:
	call_id string
	// serde(default, skip_serializing_if = Option::is_none)
	turn_id      ?string
	tool         string
	connector_id string
	// serde(default, skip_serializing_if = Option::is_none)
	link_id ?string
	uri     string
	// serde(default, skip_serializing_if = std::ops::Not::not)
	ambiguous_account bool
}

// Client extensions that must not be advertised to MCP servers.
const mcp_client_only_extension_ids = [openai_standard_form_input_extension_id]

// MCP extensions supplied by the client that created a Codex session.
pub struct ClientMcpExtensions {
	extensions map[string]serde_json.Value
}

// V's owned representation of the source IntoIterator<(String, Value)> item.
pub struct McpExtensionEntry {
pub:
	id       string
	settings serde_json.Value
}

// Creates a session extension set from trusted client declarations.
pub fn ClientMcpExtensions.new[I](extensions I) ClientMcpExtensions {
	// V arrays need the existing consuming Vec adapter; other source-shaped
	// IntoIterator owners expose their translated into_iter method directly.
	$if I is []McpExtensionEntry {
		return collect_extensions(std_iter.owned_array(extensions).into_iter())
	} $else {
		return collect_extensions(extensions.into_iter())
	}
}

fn collect_extensions[I](iterator I) ClientMcpExtensions {
	mut entries := iterator
	mut collected := map[string]serde_json.Value{}
	for {
		entry := entries.next() or { break }
		collected[entry.id] = entry.settings
	}
	return ClientMcpExtensions{ extensions: collected }
}

// Returns whether the client declared the given extension.
pub fn (extensions &ClientMcpExtensions) contains(extension_id &string) bool {
	return *extension_id in extensions.extensions
}

// Returns the client's settings for the given extension.
pub fn (extensions &ClientMcpExtensions) get(extension_id &string) serde_json.BorrowedValue {
	if *extension_id in extensions.extensions {
		// The owner is shared and cannot mutate while this view is used. V's
		// map reference syntax is unsafe solely because absent keys are invalid;
		// the membership check above establishes the required existing key.
		return serde_json.BorrowedValue{ has_value: true, value: unsafe { &extensions.extensions[*extension_id] } }
	}
	return serde_json.BorrowedValue{}
}

// Returns only client extensions that should be advertised to MCP servers.
pub fn (extensions &ClientMcpExtensions) for_mcp_servers() ClientMcpExtensions {
	mut entries := []McpExtensionEntry{}
	mut iter := extensions.iter()
	for {
		entry := iter.next() or { break }
		if entry.id !in mcp_client_only_extension_ids {
			entries << McpExtensionEntry{ id: entry.id, settings: entry.settings.clone() }
		}
	}
	return ClientMcpExtensions.new(entries)
}

// Iterates over the extensions and their settings.
// V cannot expose HashMap's borrowed key iterator. As with the translated CLI
// map iterator, a temporary owned key snapshot supplies traversal; settings
// retain references into the shared owner. HashMap iteration order is unspecified.
pub fn (extensions &ClientMcpExtensions) iter() ClientMcpExtensionsIter {
	return ClientMcpExtensionsIter{ owner: extensions, keys: extensions.extensions.keys() }
}

pub struct ClientMcpExtensionsIter {
	owner &ClientMcpExtensions
mut:
	keys  []string
	index int
}

pub struct BorrowedMcpExtension {
pub:
	// The returned key owns the text that Rust can borrow from its map.
	id       string
	settings &serde_json.Value
}

pub fn (mut iter ClientMcpExtensionsIter) next() ?BorrowedMcpExtension {
	if iter.index >= iter.keys.len { return none }
	key := &iter.keys[iter.index]
	iter.index++
	value := iter.owner.get(key)
	assert value.has_value
	return BorrowedMcpExtension{ id: key.clone(), settings: value.value }
}

// ID of a request, which can be either a string or an integer.
// Serde is untagged; TS exports Integer as number. A wrapper keeps V's generic
// JSON encoder from introducing its own sum-type discriminator.
pub type RequestIdVariant = string | i64

@[noinit]
pub struct RequestId {
pub:
	variant RequestIdVariant
}

pub fn RequestId.string(value string) RequestId {
	return RequestId{ variant: value }
}

pub fn RequestId.integer(value i64) RequestId {
	return RequestId{ variant: value }
}

pub fn (id &RequestId) str() string {
	value := &id.variant
	match value {
		string { return value.clone() }
		i64 { return value.str() }
	}
}

pub fn (id &RequestId) display_fmt[F](mut formatter F) ! {
	value := &id.variant
	match value {
		string { formatter.write_str(&value)! }
		i64 { formatter.display_i64(value)! }
	}
}

// Presentation metadata advertised by an initialized MCP server.
// Public field names serialize as camelCase; absent optional values are null.
pub struct McpServerInfo {
pub:
	name        string
	title       ?string
	version     string
	description ?string
	icons       ?[]serde_json.Value
	website_url ?string
}

// Definition for a tool the client can call.
// All Option fields use serde(default, skip_serializing_if = Option::is_none)
// and ts(optional). meta is named _meta on the wire; other names are camelCase.
pub struct Tool {
pub:
	name          string
	title         ?string
	description   ?string
	input_schema  serde_json.Value
	output_schema ?serde_json.Value
	annotations   ?serde_json.Value
	icons         ?[]serde_json.Value
	meta          ?serde_json.Value
}

// A known resource that the server is capable of reading.
// All Option fields use serde(default, skip_serializing_if = Option::is_none)
// and ts(optional). size exports as number; meta is named _meta on the wire.
pub struct Resource {
pub:
	annotations ?serde_json.Value
	description ?string
	mime_type   ?string
	name        string
	size        ?i64
	title       ?string
	uri         string
	icons       ?[]serde_json.Value
	meta        ?serde_json.Value
}

// Contents returned when reading a resource from an MCP server.
// Serde is untagged; Text is attempted before Blob. Both variant fields use
// camelCase, and their Option fields are defaulted, omitted when absent, and
// ts(optional). meta is named _meta on the wire.
pub type ResourceContentVariant = ResourceContentText | ResourceContentBlob

@[noinit]
pub struct ResourceContent {
pub:
	variant ResourceContentVariant
}

pub fn ResourceContent.from_variant(value ResourceContentVariant) ResourceContent {
	return ResourceContent{ variant: value }
}

pub struct ResourceContentText {
pub:
	// The URI of this resource.
	uri       string
	mime_type ?string
	text      string
	meta      ?serde_json.Value
}

pub struct ResourceContentBlob {
pub:
	// The URI of this resource.
	uri       string
	mime_type ?string
	blob      string
	meta      ?serde_json.Value
}

// A template description for resources available on the server.
// Option fields are defaulted, omitted when absent, and ts(optional).
pub struct ResourceTemplate {
pub:
	annotations  ?serde_json.Value
	uri_template string
	name         string
	title        ?string
	description  ?string
	mime_type    ?string
}

// The server's response to a tool call.
// Option fields are defaulted, omitted when absent, and ts(optional).
// meta is _meta on the wire; the remaining field names use camelCase.
pub struct CallToolResult {
pub:
	content            []serde_json.Value
	structured_content ?serde_json.Value
	is_error           ?bool
	meta               ?serde_json.Value
}

// === Adapter helpers ===
//
// These types and conversions intentionally live in codex-protocol so other crates can convert
// “wire-shaped” MCP JSON (typically coming from rmcp model structs serialized with serde) into our
// TS/JsonSchema-friendly protocol types without depending on mcp-types.

fn deserialize_lossy_opt_i64(value &serde_json.Value) !DecodedOptionalI64 {
	if value.is_null() { return DecodedOptionalI64{} }
	if !value.is_number() {
		raw_text := value.to_string()
		raw := serde_json.raw_json_value(&raw_text)!
		return error('invalid type: ${raw.unexpected()}, expected a JSON number')
	}
	if integer := value.as_i64() { return DecodedOptionalI64{ value: integer } }
	if integer := value.as_u64() {
		if integer <= u64(9223372036854775807) { return DecodedOptionalI64{ value: i64(integer) } }
		return DecodedOptionalI64{}
	}
	return DecodedOptionalI64{}
}

struct ToolSerde {
	name          string
	title         ?string
	description   ?string
	input_schema  serde_json.Value
	output_schema ?serde_json.Value
	annotations   ?serde_json.Value
	icons         ?[]serde_json.Value
	meta          ?serde_json.Value
}

fn Tool.from_serde(value ToolSerde) Tool {
	return Tool{ name: value.name, title: value.title, description: value.description, input_schema: value.input_schema, output_schema: value.output_schema, annotations: value.annotations, icons: value.icons, meta: value.meta }
}

struct ResourceSerde {
	annotations ?serde_json.Value
	description ?string
	mime_type   ?string
	name        string
	size        ?i64
	title       ?string
	uri         string
	icons       ?[]serde_json.Value
	meta        ?serde_json.Value
}

fn Resource.from_serde(value ResourceSerde) Resource {
	return Resource{ annotations: value.annotations, description: value.description, mime_type: value.mime_type, name: value.name, size: value.size, title: value.title, uri: value.uri, icons: value.icons, meta: value.meta }
}

struct ResourceTemplateSerde {
	annotations  ?serde_json.Value
	uri_template string
	name         string
	title        ?string
	description  ?string
	mime_type    ?string
}

fn ResourceTemplate.from_serde(value ResourceTemplateSerde) ResourceTemplate {
	return ResourceTemplate{ annotations: value.annotations, uri_template: value.uri_template, name: value.name, title: value.title, description: value.description, mime_type: value.mime_type }
}

pub fn Tool.from_mcp_value(value serde_json.Value) !Tool {
	return Tool.from_serde(serde_json.from_value_owned[ToolSerde](value, tool_serde_from_value)!)
}

pub fn Resource.from_mcp_value(value serde_json.Value) !Resource {
	return Resource.from_serde(serde_json.from_value_owned[ResourceSerde](value, resource_serde_from_value)!)
}

pub fn ResourceTemplate.from_mcp_value(value serde_json.Value) !ResourceTemplate {
	return ResourceTemplate.from_serde(serde_json.from_value_owned[ResourceTemplateSerde](value, resource_template_serde_from_value)!)
}
