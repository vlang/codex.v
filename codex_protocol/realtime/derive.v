module realtime

// These are explicit expansions of the source Clone and PartialEq derives.
// Copy enum fields are copied; every resource-bearing field is cloned at the
// source's derived Clone boundary.
pub fn (item &RealtimeItem) clone() RealtimeItem {
	return RealtimeItem{
		id:                  item.id.clone()
		realtime_session_id: item.realtime_session_id.clone()
		content:             item.content.clone()
	}
}

pub fn (content &RealtimeItemContent) clone() RealtimeItemContent {
	value := &content.variant
	return RealtimeItemContent.from_variant(match value {
		RealtimeSessionStarted { RealtimeSessionStarted{} }
		TranscriptSegment { TranscriptSegment{ role: value.role, text: value.text.clone() } }
		BemItemPromoted {
			BemItemPromoted{ turn_id: value.turn_id.clone(), item_id: value.item_id.clone(), presentation: value.presentation.clone() }
		}
		RealtimeSessionClosed { RealtimeSessionClosed{ outcome: value.outcome } }
	})
}

pub fn (outcome RealtimeSessionOutcome) clone() RealtimeSessionOutcome {
	return outcome
}

pub fn (role RealtimeTranscriptRole) clone() RealtimeTranscriptRole {
	return role
}

pub fn (presentation &BemItemPresentation) clone() BemItemPresentation {
	value := &presentation.variant
	return BemItemPresentation.from_variant(match value {
		WholeItem { WholeItem{} }
		InlineMarkdown { InlineMarkdown{} }
		InlineVisualization { InlineVisualization{ index: value.index } }
	})
}

pub fn (item &RealtimeItem) == (other &RealtimeItem) bool {
	return item.id == other.id && item.realtime_session_id == other.realtime_session_id
		&& item.content.equals(&other.content)
}

pub fn (content &RealtimeItemContent) equals(other &RealtimeItemContent) bool {
	value := &content.variant
	other_value := &other.variant
	match value {
		RealtimeSessionStarted { return other_value is RealtimeSessionStarted }
		TranscriptSegment {
			if other_value is TranscriptSegment {
				return value.role == other_value.role && value.text == other_value.text
			}
		}
		BemItemPromoted {
			if other_value is BemItemPromoted {
				return value.turn_id == other_value.turn_id && value.item_id == other_value.item_id
					&& value.presentation.equals(&other_value.presentation)
			}
		}
		RealtimeSessionClosed {
			if other_value is RealtimeSessionClosed { return value.outcome == other_value.outcome }
		}
	}
	return false
}

pub fn (content &RealtimeItemContent) == (other &RealtimeItemContent) bool {
	return content.equals(other)
}

pub fn (presentation &BemItemPresentation) equals(other &BemItemPresentation) bool {
	value := &presentation.variant
	other_value := &other.variant
	match value {
		WholeItem { return other_value is WholeItem }
		InlineMarkdown { return other_value is InlineMarkdown }
		InlineVisualization {
			if other_value is InlineVisualization { return value.index == other_value.index }
		}
	}
	return false
}

pub fn (presentation &BemItemPresentation) == (other &BemItemPresentation) bool {
	return presentation.equals(other)
}

// Debug retains Rust's declaration/variant spellings and delegates field
// formatting and failures to the caller's formatter, as the original derive does.
pub fn (item &RealtimeItem) debug_fmt[F](mut formatter F) ! {
	name := 'RealtimeItem'
	id_name := 'id'
	session_name := 'realtime_session_id'
	content_name := 'content'
	formatter.debug_struct_field3_finish(&name, &id_name, &item.id, &session_name,
		&item.realtime_session_id, &content_name, &item.content)!
}

pub fn (content &RealtimeItemContent) debug_fmt[F](mut formatter F) ! {
	value := &content.variant
	match value {
		RealtimeSessionStarted {
			name := 'RealtimeSessionStarted'
			formatter.write_str(&name)!
		}
		TranscriptSegment {
			name := 'TranscriptSegment'
			role_name := 'role'
			text_name := 'text'
			formatter.debug_struct_field2_finish(&name, &role_name, &value.role, &text_name, &value.text)!
		}
		BemItemPromoted {
			name := 'BemItemPromoted'
			turn_name := 'turn_id'
			item_name := 'item_id'
			presentation_name := 'presentation'
			formatter.debug_struct_field3_finish(&name, &turn_name, &value.turn_id, &item_name,
				&value.item_id, &presentation_name, &value.presentation)!
		}
		RealtimeSessionClosed {
			name := 'RealtimeSessionClosed'
			outcome_name := 'outcome'
			formatter.debug_struct_field1_finish(&name, &outcome_name, &value.outcome)!
		}
	}
}

pub fn (outcome RealtimeSessionOutcome) debug_fmt[F](mut formatter F) ! {
	name := match outcome {
		.ended { 'Ended' }
		.failed { 'Failed' }
	}
	formatter.write_str(&name)!
}

pub fn (role RealtimeTranscriptRole) debug_fmt[F](mut formatter F) ! {
	name := match role {
		.user { 'User' }
		.assistant { 'Assistant' }
	}
	formatter.write_str(&name)!
}

pub fn (presentation &BemItemPresentation) debug_fmt[F](mut formatter F) ! {
	value := &presentation.variant
	match value {
		WholeItem {
			name := 'WholeItem'
			formatter.write_str(&name)!
		}
		InlineMarkdown {
			name := 'InlineMarkdown'
			formatter.write_str(&name)!
		}
		InlineVisualization {
			name := 'InlineVisualization'
			index_name := 'index'
			formatter.debug_struct_field1_finish(&name, &index_name, &value.index)!
		}
	}
}
