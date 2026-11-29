module codex_utils_template

fn template_owned_fixture(value string) string {
	$if ownership ? {
		return value.to_owned()
	} $else {
		return value.clone()
	}
}

fn test_borrowed_template_and_source_survive_repeated_rendering() ! {
	source := template_owned_fixture('Hello, {{ name }}. {{ name }}!')
	template := Template.parse(&source)!
	assert template.render([
		TemplateVariable{template_owned_fixture('name'), template_owned_fixture('Codex')},
	])! == 'Hello, Codex. Codex!'
	assert template.render([
		TemplateVariable{template_owned_fixture('name'), template_owned_fixture('builder')},
	])! == 'Hello, builder. builder!'
	cloned := template.clone()
	assert template == cloned
	assert cloned.render([
		TemplateVariable{template_owned_fixture('name'), template_owned_fixture('V')},
	])! == 'Hello, V. V!'
	assert template.placeholders() == ['name']
	assert source == 'Hello, {{ name }}. {{ name }}!'
}

fn test_owned_error_causes_and_clones_remain_reusable() {
	wrapped := TemplateError.from_render(TemplateRenderError{
		kind: .missing_value
		name: template_owned_fixture('name')
	})
	cause := wrapped.source()
	assert *cause is TemplateRenderError
	assert wrapped.msg() == 'template placeholder `name` is missing a value'
	copy := wrapped.clone()
	assert wrapped == copy
	assert copy.msg() == wrapped.msg()
	assert *wrapped.source() == *copy.source()
}

fn test_unicode_trimming_and_parse_offsets_match_rust() ! {
	source := '🙂{{\u0085 name \u3000}}é'
	template := Template.parse(&source)!
	assert template.placeholders() == ['name']
	assert template.render([TemplateVariable{'name', 'Codex'}])! == '🙂Codexé'
	invalid := '🙂{{\u0085\u3000}}'
	if _ := Template.parse(&invalid) {
		assert false, 'Unicode whitespace must leave an empty placeholder'
	} else {
		assert err is TemplateParseError
		assert err as TemplateParseError == TemplateParseError{ kind: .empty_placeholder, start: 4 }
	}
	obsolete_whitespace := '{{\u180e}}'
	assert Template.parse(&obsolete_whitespace)!.placeholders() == ['\u180e']
}

fn test_validation_keeps_btree_order_and_duplicate_priority() ! {
	source := '{{ z }} {{ a }}'
	template := Template.parse(&source)!
	if _ := template.render([]TemplateVariable{}) {
		assert false, 'expected the lexicographically first missing placeholder'
	} else {
		assert err is TemplateRenderError
		assert err as TemplateRenderError == TemplateRenderError{ kind: .missing_value, name: 'a' }
	}
	if _ := template.render([TemplateVariable{'z', 'one'}, TemplateVariable{'z', 'two'}]) {
		assert false, 'duplicate detection must precede missing-value detection'
	} else {
		assert err is TemplateRenderError
		assert err as TemplateRenderError == TemplateRenderError{ kind: .duplicate_value, name: 'z' }
	}
	empty := ''
	no_placeholders := Template.parse(&empty)!
	if _ := no_placeholders.render([TemplateVariable{'z', 'one'}, TemplateVariable{'a', 'two'}]) {
		assert false, 'expected the lexicographically first extra value'
	} else {
		assert err is TemplateRenderError
		assert err as TemplateRenderError == TemplateRenderError{ kind: .extra_value, name: 'a' }
	}
}

fn test_error_display_preserves_rust_formatter_escapes() {
	assert TemplateParseError{ kind: .empty_placeholder, start: 7 }.msg() == 'template placeholder at byte 7 is empty'
	assert TemplateParseError{ kind: .nested_placeholder, start: 7 }.msg() == 'template placeholder starting at byte 7 contains a nested `{`'
	assert TemplateParseError{ kind: .unmatched_closing_delimiter, start: 7 }.msg() == 'template contains an unmatched `}` at byte 7'
	assert TemplateParseError{ kind: .unterminated_placeholder, start: 7 }.msg() == 'template placeholder starting at byte 7 is missing `}`'
}
