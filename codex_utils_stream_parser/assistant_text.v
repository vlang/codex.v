module codex_utils_stream_parser

// Source: codex-rs/utils/stream-parser/src/assistant_text.rs.
pub struct AssistantTextChunk {
pub mut:
	visible_text  string
	citations     []string
	plan_segments []ProposedPlanSegment
}

pub fn (chunk &AssistantTextChunk) is_empty() bool {
	return chunk.visible_text.len == 0 && chunk.citations.len == 0 && chunk.plan_segments.len == 0
}

pub fn (chunk &AssistantTextChunk) clone() AssistantTextChunk {
	mut plans := []ProposedPlanSegment{cap: chunk.plan_segments.len}
	for i in 0 .. chunk.plan_segments.len { plans << chunk.plan_segments[i].clone() }
	return AssistantTextChunk{ visible_text: chunk.visible_text.clone(), citations: chunk.citations.clone(), plan_segments: plans }
}

// Parses assistant text streaming markup in one pass:
// - strips `<oai-mem-citation>` tags and extracts citation payloads
// - in plan mode, also strips `<proposed_plan>` blocks and emits plan segments
pub struct AssistantTextStreamParser {
mut:
	plan_mode bool
	citations CitationStreamParser = CitationStreamParser.new()
	plan      ProposedPlanParser   = ProposedPlanParser.new()
}

pub fn AssistantTextStreamParser.new(plan_mode bool) AssistantTextStreamParser {
	return AssistantTextStreamParser{ plan_mode: plan_mode }
}

pub fn (mut parser AssistantTextStreamParser) push_str(chunk &string) AssistantTextChunk {
	citation_chunk := parser.citations.push_str(chunk)
	mut out := parser.parse_visible_text(citation_chunk.visible_text)
	out.citations = citation_chunk.extracted
	return out
}

pub fn (mut parser AssistantTextStreamParser) finish() AssistantTextChunk {
	citation_chunk := parser.citations.finish()
	mut out := parser.parse_visible_text(citation_chunk.visible_text)
	if parser.plan_mode {
		tail := parser.plan.finish()
		if !tail.is_empty() {
			out.visible_text += tail.visible_text
			extend_stream_values(mut out.plan_segments, tail.extracted)
		}
	}
	out.citations = citation_chunk.extracted
	return out
}

fn (mut parser AssistantTextStreamParser) parse_visible_text(visible_text string) AssistantTextChunk {
	if !parser.plan_mode { return AssistantTextChunk{ visible_text: visible_text } }
	plan_chunk := parser.plan.push_str(&visible_text)
	return AssistantTextChunk{ visible_text: plan_chunk.visible_text, plan_segments: plan_chunk.extracted }
}
