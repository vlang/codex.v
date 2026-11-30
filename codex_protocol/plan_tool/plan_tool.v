module plan_tool

// Translated from protocol/src/plan_tool.rs at Codex
// 8e694e955ae02ca737230a5468c55d5847074072. The source derives Debug, Clone,
// Serialize, Deserialize, JsonSchema, and TS for all three declarations.
// JsonSchema/TS retain these declarations and serde names; their generator
// runtimes are distinct from the concrete runtime codecs in serialize.v.

// Types for the TODO tool arguments matching codex-vscode/todo-mcp/src/main.rs
pub enum StepStatus {
	pending
	in_progress
	completed
}

// The source rejects unknown fields when deserializing this structure.
pub struct PlanItemArg {
pub:
	step   string
	status StepStatus
}

// The source rejects unknown fields when deserializing this structure.
pub struct UpdatePlanArgs {
pub:
	// Arguments for the `update_plan` todo/checklist tool (not plan mode).
	// #[serde(default)] supplies None only for the optional explanation.
	explanation ?string
	plan        []PlanItemArg
}
