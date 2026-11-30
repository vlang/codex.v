module mcp

import encoding.utf8
import serde_json

// V cannot combine a Result and Option return directly. This allocation-free
// wrapper retains both independently: decoding errors are Result errors, while
// absent or out-of-range numbers are a successful None.
struct DecodedOptionalI64 {
	value ?i64
}

fn validate_utf8(text &string) ! {
	if !utf8.validate(text.str, text.len) { return error('invalid unicode code point') }
}

fn deserialize_string(value &serde_json.RawJsonValue) !string {
	text := value.string_owned()!
	validate_utf8(&text)!
	return text
}

fn deserialize_bool(value &serde_json.RawJsonValue) !bool {
	if value.text == 'true' { return true }
	if value.text == 'false' { return false }
	return error('invalid type: ${value.unexpected()}, expected a boolean')
}

fn deserialize_json_values(value &serde_json.RawJsonValue) ![]serde_json.Value {
	items := value.sequence_values()!
	mut values := []serde_json.Value{cap: items.len}
	for index in 0 .. items.len {
		values << serde_json.from_str(&items[index].text)!
	}
	return values
}

fn deserialize_strings(value &serde_json.RawJsonValue) ![]string {
	items := value.sequence_values()!
	mut strings := []string{cap: items.len}
	for index in 0 .. items.len { strings << deserialize_string(&items[index])! }
	return strings
}

fn deserialize_origins(value &serde_json.RawJsonValue) ![]McpResourceOrigin {
	items := value.sequence_values()!
	mut origins := []McpResourceOrigin{cap: items.len}
	for index in 0 .. items.len {
		origins << McpResourceOrigin.deserialize_json(&items[index].text)!
	}
	return origins
}

fn serialize_json_values(values &[]serde_json.Value) !string {
	mut items := []string{cap: values.len}
	for index in 0 .. values.len { items << values[index].serialize_json()! }
	return '[' + items.join(',') + ']'
}

fn serialize_strings(values &[]string) string {
	mut items := []string{cap: values.len}
	// The shared slice is not mutated and each index is bounded by its length.
	for index in 0 .. values.len { items << serde_json.quote_string(unsafe { &values[index] }) }
	return '[' + items.join(',') + ']'
}

fn serialize_origins(values &[]McpResourceOrigin) !string {
	mut items := []string{cap: values.len}
	for index in 0 .. values.len { items << values[index].serialize_json()! }
	return '[' + items.join(',') + ']'
}

fn clone_json_values(values &[]serde_json.Value) []serde_json.Value {
	mut cloned := []serde_json.Value{cap: values.len}
	for index in 0 .. values.len { cloned << values[index].clone() }
	return cloned
}

fn clone_origins(values &[]McpResourceOrigin) []McpResourceOrigin {
	mut cloned := []McpResourceOrigin{cap: values.len}
	for index in 0 .. values.len { cloned << values[index].clone() }
	return cloned
}

fn json_values_equal(values &[]serde_json.Value, other &[]serde_json.Value) bool {
	if values.len != other.len { return false }
	for index in 0 .. values.len {
		// Both shared slices retain their storage; their equal lengths bound index.
		if !values[index].equals(unsafe { &other[index] }) { return false }
	}
	return true
}

pub fn McpResourceOriginCheckpoint.default() McpResourceOriginCheckpoint {
	return McpResourceOriginCheckpoint{}
}

pub fn ClientMcpExtensions.default() ClientMcpExtensions {
	return ClientMcpExtensions{}
}

pub fn (extensions &ClientMcpExtensions) clone() ClientMcpExtensions {
	mut entries := []McpExtensionEntry{cap: extensions.extensions.len}
	mut iter := extensions.iter()
	for {
		entry := iter.next() or { break }
		entries << McpExtensionEntry{ id: entry.id, settings: entry.settings.clone() }
	}
	return ClientMcpExtensions.new(entries)
}

pub fn (extensions &ClientMcpExtensions) == (other &ClientMcpExtensions) bool {
	if extensions.extensions.len != other.extensions.len { return false }
	mut iter := extensions.iter()
	for {
		entry := iter.next() or { break }
		right := other.get(&entry.id)
		if !right.has_value || !entry.settings.equals(right.value) { return false }
	}
	return true
}

pub fn (extensions &ClientMcpExtensions) debug_fmt[F](mut formatter F) ! {
	type_name := 'ClientMcpExtensions'
	field := 'extensions'
	formatter.debug_struct_field1_finish(&type_name, &field, &extensions.extensions)!
}

pub fn (status McpServerConnectionStatus) clone() McpServerConnectionStatus {
	return status
}

pub fn (status McpServerConnectionStatus) debug_fmt[F](mut formatter F) ! {
	name := match status {
		.not_started { 'NotStarted' }
		.starting { 'Starting' }
		.connected { 'Connected' }
		.authentication_required { 'AuthenticationRequired' }
		.failed { 'Failed' }
		.cancelled { 'Cancelled' }
		.disabled { 'Disabled' }
	}
	formatter.write_str(&name)!
}

pub fn (status McpServerConnectionStatus) serialize_json() !string {
	name := match status {
		.not_started { 'notStarted' }
		.starting { 'starting' }
		.connected { 'connected' }
		.authentication_required { 'authenticationRequired' }
		.failed { 'failed' }
		.cancelled { 'cancelled' }
		.disabled { 'disabled' }
	}
	return serde_json.quote_string(&name)
}

pub fn (status McpServerConnectionStatus) to_json() string {
	return status.serialize_json() or { panic(err) }
}

pub fn McpServerConnectionStatus.deserialize_json(text &string) !McpServerConnectionStatus {
	validate_utf8(text)!
	value := serde_json.raw_json_value(text)!
	if value.text.starts_with('"') {
		name := value.string_owned()!
		return connection_status_from_name(&name)
	}
	if !value.text.starts_with('{') { return error('expected value') }
	fields := value.object_fields()!
	if fields.len == 0 { return error('expected value') }
	status := connection_status_from_name(&fields[0].name)!
	if fields[0].value.text != 'null' {
		return error('invalid type: ${fields[0].value.unexpected()}, expected unit')
	}
	if fields.len != 1 { return error('expected value') }
	return status
}

fn connection_status_from_name(name &string) !McpServerConnectionStatus {
	return match *name {
		'notStarted' { McpServerConnectionStatus.not_started }
		'starting' { McpServerConnectionStatus.starting }
		'connected' { McpServerConnectionStatus.connected }
		'authenticationRequired' { McpServerConnectionStatus.authentication_required }
		'failed' { McpServerConnectionStatus.failed }
		'cancelled' { McpServerConnectionStatus.cancelled }
		'disabled' { McpServerConnectionStatus.disabled }
		else {
			return error('unknown variant `${*name}`, expected one of `notStarted`, `starting`, `connected`, `authenticationRequired`, `failed`, `cancelled`, `disabled`')
		}
	}
}

pub fn (id &RequestId) clone() RequestId {
	value := &id.variant
	match value {
		string { return RequestId.string(value.clone()) }
		i64 { return RequestId.integer(value) }
	}
}

pub fn (id &RequestId) == (other &RequestId) bool {
	value := &id.variant
	right := &other.variant
	match value {
		string {
			if right is string { return value == right }
		}
		i64 {
			if right is i64 { return value == right }
		}
	}
	return false
}

pub fn (id &RequestId) hash[H](mut state H) {
	value := &id.variant
	match value {
		string {
			state.write_isize(isize(0))
			state.write_str(&value)
		}
		i64 {
			state.write_isize(isize(1))
			state.write_i64(value)
		}
	}
}

pub fn (id &RequestId) debug_fmt[F](mut formatter F) ! {
	value := &id.variant
	match value {
		string {
			name := 'String'
			formatter.debug_tuple_field1_finish(&name, &value)!
		}
		i64 {
			name := 'Integer'
			formatter.debug_tuple_field1_finish(&name, &value)!
		}
	}
}

pub fn (id &RequestId) serialize_json() !string {
	value := &id.variant
	match value {
		string { return serde_json.quote_string(&value) }
		i64 { return value.str() }
	}
}

pub fn (id &RequestId) to_json() string {
	return id.serialize_json() or { panic(err) }
}

pub fn RequestId.deserialize_json(text &string) !RequestId {
	validate_utf8(text)!
	// serde_derive's untagged enum first buffers Content, then tries the
	// String and Integer variants in declaration order. The shared Value
	// parser supplies the buffered numeric representation.
	value := serde_json.from_str(text)!
	if value.is_string() { return RequestId.string(value.string_owned()!) }
	if number := value.as_i64() { return RequestId.integer(number) }
	return error('data did not match any variant of untagged enum RequestId')
}

pub fn (content &ResourceContent) clone() ResourceContent {
	value := &content.variant
	match value {
		ResourceContentText { return ResourceContent.from_variant(value.clone()) }
		ResourceContentBlob { return ResourceContent.from_variant(value.clone()) }
	}
}

pub fn (content &ResourceContent) == (other &ResourceContent) bool {
	value := &content.variant
	right := &other.variant
	match value {
		ResourceContentText {
			if right is ResourceContentText { return value.equals(&right) }
		}
		ResourceContentBlob {
			if right is ResourceContentBlob { return value.equals(&right) }
		}
	}
	return false
}

pub fn (content &ResourceContent) debug_fmt[F](mut formatter F) ! {
	value := &content.variant
	match value {
		ResourceContentText { value.debug_fmt(mut formatter)! }
		ResourceContentBlob { value.debug_fmt(mut formatter)! }
	}
}

pub fn (content &ResourceContent) serialize_json() !string {
	value := &content.variant
	match value {
		ResourceContentText { return value.serialize_json()! }
		ResourceContentBlob { return value.serialize_json()! }
	}
}

pub fn (content &ResourceContent) to_json() string {
	return content.serialize_json() or { panic(err) }
}

pub fn ResourceContent.deserialize_json(text &string) !ResourceContent {
	validate_utf8(text)!
	// Buffer Content before trying either variant; this preserves malformed
	// input failures ahead of the untagged variant mismatch and recursion checks.
	_ = serde_json.deserialize_content_at_depth(text, 0)!
	if value := ResourceContentText.deserialize_json(text) {
		return ResourceContent.from_variant(value)
	}
	if value := ResourceContentBlob.deserialize_json(text) {
		return ResourceContent.from_variant(value)
	}
	return error('data did not match any variant of untagged enum ResourceContent')
}

struct DecodedOptionalString {
	value ?string
}

struct DecodedOptionalJson {
	value ?serde_json.Value
}

struct DecodedOptionalJsonArray {
	value ?[]serde_json.Value
}

// serde's String visitor accepts only an owned string from the consuming
// Value deserializer and transfers that allocation into the result.
fn owned_string(value serde_json.Value) !string {
	variant := value.into_variant()
	match variant {
		string {
			validate_utf8(&variant)!
			return variant
		}
		else { return error('invalid type: ${variant_unexpected(&variant)}, expected a string') }
	}
}

fn owned_optional_string(value serde_json.Value) !DecodedOptionalString {
	if value.is_null() { return DecodedOptionalString{} }
	return DecodedOptionalString{ value: owned_string(value)! }
}

fn owned_optional_json(value serde_json.Value) !DecodedOptionalJson {
	if value.is_null() { return DecodedOptionalJson{} }
	return DecodedOptionalJson{ value: value }
}

fn owned_optional_json_array(value serde_json.Value) !DecodedOptionalJsonArray {
	if value.is_null() { return DecodedOptionalJsonArray{} }
	variant := value.into_variant()
	match variant {
		serde_json.Array {
			mut iter := variant.into_iter()
			mut values := []serde_json.Value{}
			for {
				item := iter.next() or { break }
				values << item
			}
			return DecodedOptionalJsonArray{ value: values }
		}
		else { return error('invalid type: ${variant_unexpected(&variant)}, expected a sequence') }
	}
}

fn variant_unexpected(value &serde_json.ValueVariant) string {
	match value {
		serde_json.Null { return 'unit value' }
		bool { return 'boolean `${value}`' }
		string { return 'string ${serde_json.quote_string(&value)}' }
		// Number::unexpected under the workspace's arbitrary_precision feature.
		serde_json.Number { return 'number' }
		serde_json.Array { return 'sequence' }
		serde_json.Map { return 'map' }
	}
}
