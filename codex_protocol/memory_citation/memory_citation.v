module memory_citation

// Translated from protocol/src/memory_citation.rs at Codex
// 8e694e955ae02ca737230a5468c55d5847074072. Runtime derives are expanded in
// derive.v and serialize.v. TS/JsonSchema describe these camelCase fields;
// their compile-time generators remain separate dependencies.

// The empty initializer implements the source Default: both vectors are empty.
// Default is not a serde(default) attribute; both wire fields remain required.
pub struct MemoryCitation {
pub mut:
	entries     []MemoryCitationEntry
	rollout_ids []string
}

pub struct MemoryCitationEntry {
pub mut:
	path       string
	line_start u32
	line_end   u32
	note       string
}
