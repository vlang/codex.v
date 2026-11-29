module codex_utils_stream_parser

import std_iter

// Source: codex-rs/utils/stream-parser/src/proposed_plan.rs.
const plan_open_tag = '<proposed_plan>'
const plan_close_tag = '</proposed_plan>'

enum PlanTag {
	proposed_plan
}

pub enum ProposedPlanSegmentKind {
	normal
	proposed_plan_start
	proposed_plan_delta
	proposed_plan_end
}

// Rust's payload enum is represented explicitly with its tag and owned text.
pub struct ProposedPlanSegment {
pub:
	kind ProposedPlanSegmentKind
	text string
}

pub fn (segment &ProposedPlanSegment) clone() ProposedPlanSegment {
	return ProposedPlanSegment{ kind: segment.kind, text: segment.text.clone() }
}

// Parser for `<proposed_plan>` blocks emitted in plan mode.
//
// Implements StreamTextParser so callers can consume:
// - `visible_text`: normal assistant text with plan blocks removed
// - `extracted`: ordered plan segments (includes `Normal(...)` segments for ordering fidelity)
pub struct ProposedPlanParser {
mut:
	parser TaggedLineParser[PlanTag] = TaggedLineParser.new([TagSpec[PlanTag]{ open: plan_open_tag, close: plan_close_tag, tag: .proposed_plan }])
}

pub fn ProposedPlanParser.new() ProposedPlanParser { return ProposedPlanParser{} }

pub fn (mut parser ProposedPlanParser) push_str(chunk &string) StreamTextChunk[ProposedPlanSegment] {
	return map_segments(parser.parser.parse(chunk))
}

pub fn (mut parser ProposedPlanParser) finish() StreamTextChunk[ProposedPlanSegment] {
	return map_segments(parser.parser.finish())
}

fn map_segments(segments []TaggedLineSegment[PlanTag]) StreamTextChunk[ProposedPlanSegment] {
	mut out := StreamTextChunk[ProposedPlanSegment]{}
	mut iter := std_iter.owned_array(segments).into_iter()
	for {
		segment := iter.next() or { break }
		mapped := match segment.kind {
			.normal { ProposedPlanSegment{ kind: .normal, text: segment.text } }
			.tag_start { ProposedPlanSegment{ kind: .proposed_plan_start } }
			.tag_delta { ProposedPlanSegment{ kind: .proposed_plan_delta, text: segment.text } }
			.tag_end { ProposedPlanSegment{ kind: .proposed_plan_end } }
		}
		if mapped.kind == .normal { out.visible_text += mapped.text }
		out.extracted << mapped
	}
	return out
}

pub fn strip_proposed_plan_blocks(text &string) string {
	mut parser := ProposedPlanParser.new()
	mut out := parser.push_str(text).visible_text
	out += parser.finish().visible_text
	return out
}

pub fn extract_proposed_plan_text(text &string) ?string {
	mut parser := ProposedPlanParser.new()
	mut plan_text := ''
	mut saw_plan_block := false
	mut first := parser.push_str(text)
	tail := parser.finish()
	extend_stream_values(mut first.extracted, tail.extracted)
	mut iter := std_iter.owned_array(first.extracted).into_iter()
	for {
		segment := iter.next() or { break }
		match segment.kind {
			.proposed_plan_start {
				saw_plan_block = true
				plan_text = ''
			}
			.proposed_plan_delta { plan_text += segment.text }
			.proposed_plan_end, .normal {}
		}
	}
	if saw_plan_block { return plan_text }
	return none
}
