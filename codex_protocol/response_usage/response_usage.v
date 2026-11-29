// Per-response usage metadata reported by the upstream service, without aggregation.
module response_usage

import serde_json

// Translated from protocol/src/response_usage.rs at Codex
// 8e694e955ae02ca737230a5468c55d5847074072.

// Usage metadata reported for one upstream response.
// The source's TS and JsonSchema derives describe these two nullable fields;
// their TypeScript/schema generators are not translated here.
pub struct ResponseUsageMetadata {
pub mut:
	amount   ?string
	metadata ?serde_json.Value
}

// Default is the empty initializer: both Options are None. Clone retains each
// discriminant and makes owned copies at the source's derive(Clone) boundary.
pub fn (usage &ResponseUsageMetadata) clone() ResponseUsageMetadata {
	mut amount := ?string(none)
	mut metadata := ?serde_json.Value(none)
	if value := usage.amount { amount = value.clone() }
	if value := usage.metadata { metadata = value.clone() }
	return ResponseUsageMetadata{ amount: amount, metadata: metadata }
}

pub fn (usage &ResponseUsageMetadata) == (other &ResponseUsageMetadata) bool {
	if amount := usage.amount {
		if other_amount := other.amount {
			if amount != other_amount { return false }
		} else {
			return false
		}
	} else if other.amount != none {
		return false
	}

	if metadata := usage.metadata {
		if other_metadata := other.metadata { return metadata.equals(&other_metadata) }
		return false
	}
	return other.metadata == none
}

// Safe owner-retaining views of Rust's &Option<String> and &Option<Value>.
// V cannot reliably construct references to resource-bearing Option values.
pub struct BorrowedAmount {
pub:
	owner &ResponseUsageMetadata
}

pub struct BorrowedMetadata {
pub:
	owner &ResponseUsageMetadata
}

// Rust 1.95.0's Debug derive dispatches this two-field formatter operation.
// The caller supplies the formatter, preserving its Option/Value formatting
// and errors without introducing another JSON or Rust-debug string formatter.
pub fn (usage &ResponseUsageMetadata) debug_fmt[F](mut formatter F) ! {
	amount := BorrowedAmount{ owner: usage }
	metadata := BorrowedMetadata{ owner: usage }
	type_name := 'ResponseUsageMetadata'
	amount_field := 'amount'
	metadata_field := 'metadata'
	formatter.debug_struct_field2_finish(&type_name, &amount_field, &amount, &metadata_field, &metadata)!
}
