module realtime

// Translated from protocol/src/realtime.rs at Codex
// 8e694e955ae02ca737230a5468c55d5847074072. Runtime derives are expanded in
// derive.v and serialize.v. TS/JsonSchema describe the same named fields and
// snake_case tags; their compile-time generators remain separate dependencies.

// A realtime thread item persisted in the canonical rollout.
pub struct RealtimeItem {
pub mut:
	id                  string
	realtime_session_id string
	// serde(flatten): the content tag and fields share the item's JSON object.
	content RealtimeItemContent
}

// The minimum facts needed to interleave realtime speech and agent work.
@[noinit]
pub struct RealtimeItemContent {
pub mut:
	variant RealtimeItemContentVariant
}

// Typed payload wrappers preserve the source enum. V's JSON encoder examines
// sum types before custom hooks; the outer wrapper prevents an extra _type tag.
pub type RealtimeItemContentVariant = RealtimeSessionStarted
	| TranscriptSegment
	| BemItemPromoted
	| RealtimeSessionClosed

pub struct RealtimeSessionStarted {}

pub struct TranscriptSegment {
pub mut:
	role RealtimeTranscriptRole
	text string
}

pub struct BemItemPromoted {
pub mut:
	turn_id      string
	item_id      string
	presentation BemItemPresentation
}

pub struct RealtimeSessionClosed {
pub mut:
	outcome RealtimeSessionOutcome
}

pub fn RealtimeItemContent.from_variant(variant RealtimeItemContentVariant) RealtimeItemContent {
	return RealtimeItemContent{ variant: variant }
}

pub fn (content RealtimeItemContent) into_variant() RealtimeItemContentVariant {
	return content.variant
}

pub enum RealtimeSessionOutcome {
	ended
	failed
}

pub enum RealtimeTranscriptRole {
	user
	assistant
}

// How an existing agent item is presented in the realtime conversation.
@[noinit]
pub struct BemItemPresentation {
pub mut:
	variant BemItemPresentationVariant
}

pub type BemItemPresentationVariant = WholeItem | InlineMarkdown | InlineVisualization

pub struct WholeItem {}

pub struct InlineMarkdown {}

pub struct InlineVisualization {
pub mut:
	index u32
}

pub fn BemItemPresentation.from_variant(variant BemItemPresentationVariant) BemItemPresentation {
	return BemItemPresentation{ variant: variant }
}

pub fn (presentation BemItemPresentation) into_variant() BemItemPresentationVariant {
	return presentation.variant
}
