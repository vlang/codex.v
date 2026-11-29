module response_usage

import serde_json

// Explicit Serialize expansion: both Option fields are present, in declaration
// order. The source has no skip_serializing_if attribute on either field.
pub fn (usage &ResponseUsageMetadata) serialize_json() !string {
	mut amount := 'null'
	mut metadata := 'null'
	if value := usage.amount { amount = serde_json.quote_string(&value) }
	if value := usage.metadata { metadata = value.serialize_json()! }
	return '{"amount":${amount},"metadata":${metadata}}'
}

// V json2's custom encoder hook preserves the same nested representation.
pub fn (usage &ResponseUsageMetadata) to_json() string {
	return usage.serialize_json() or { panic(err) }
}

// Serde 1.0.228's derived visitor accepts maps or positional sequences, checks
// duplicate fields before their values, and consumes unknown fields as
// IgnoredAny. Raw values preserve duplicates and avoid parsing ignored numbers
// into f64. Explicit Option decoding maps JSON null to None.
// The shared raw adapter prevalidates syntax and object keys: malformed-input
// error order and position diagnostics still depend on that untranslated boundary.
pub fn ResponseUsageMetadata.deserialize_json(text &string) !ResponseUsageMetadata {
	value := serde_json.raw_json_value(text)!
	if value.text.starts_with('[') {
		sequence := value.sequence_values()!
		if sequence.len == 0 {
			return error('invalid length 0, expected struct ResponseUsageMetadata with 2 elements')
		}
		mut amount := ?string(none)
		if sequence[0].text != 'null' { amount = sequence[0].string_owned()! }
		// Option supplies a missing map-key default, but without #[serde(default)]
		// neither field has a default for a missing positional sequence element.
		if sequence.len == 1 {
			return error('invalid length 1, expected struct ResponseUsageMetadata with 2 elements')
		}
		mut metadata := ?serde_json.Value(none)
		if sequence[1].text != 'null' {
			metadata = serde_json.deserialize_content_at_depth(&sequence[1].text, 1)!
		}
		if sequence.len > 2 { return error('trailing characters') }
		return ResponseUsageMetadata{ amount: amount, metadata: metadata }
	}
	if !value.text.starts_with('{') {
		return error('invalid type: ${value.unexpected()}, expected struct ResponseUsageMetadata')
	}
	fields := value.object_fields()!
	mut amount := ?string(none)
	mut amount_seen := false
	mut metadata := ?serde_json.Value(none)
	mut metadata_seen := false
	for index in 0 .. fields.len {
		field := &fields[index]
		match field.name {
			'amount' {
				if amount_seen { return error('duplicate field `amount`') }
				if field.value.text != 'null' { amount = field.value.string_owned()! }
				amount_seen = true
			}
			'metadata' {
				if metadata_seen { return error('duplicate field `metadata`') }
				if field.value.text != 'null' {
					// The enclosing struct already consumed one recursion-depth slot.
					metadata = serde_json.deserialize_content_at_depth(&field.value.text, 1)!
				}
				metadata_seen = true
			}
			else {}
		}
	}
	return ResponseUsageMetadata{ amount: amount, metadata: metadata }
}
