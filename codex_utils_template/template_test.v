module codex_utils_template

fn test_render_replaces_placeholders_with_and_without_whitespace() ! {
	source := 'Hello, {{ name }}. You are in {{place}}. {{ name }} is repeated.'
	rendered := render(&source, [TemplateVariable{'name', 'Codex'},
		TemplateVariable{'place', 'codex-rs'}])!
	assert rendered == 'Hello, Codex. You are in codex-rs. Codex is repeated.'
}

fn test_parsed_templates_can_be_reused() ! {
	source := '{{greeting}}, {{ name }}!'
	template := Template.parse(&source)!
	assert template.render([TemplateVariable{'greeting', 'Hello'}, TemplateVariable{'name', 'Codex'}])! == 'Hello, Codex!'
	assert template.render([TemplateVariable{'greeting', 'Hi'}, TemplateVariable{'name', 'builder'}])! == 'Hi, builder!'
}

fn test_placeholders_are_sorted_and_unique() ! {
	source := '{{ b }} {{ a }} {{ b }}'
	template := Template.parse(&source)!
	assert template.placeholders() == ['a', 'b']
}

fn test_render_supports_multiline_templates_and_adjacent_placeholders() ! {
	source := 'Line 1: {{first}}{{second}}\nLine 2: {{ third }}'
	rendered := render(&source, [TemplateVariable{'first', 'A'}, TemplateVariable{'second', 'B'},
		TemplateVariable{'third', 'C'}])!
	assert rendered == 'Line 1: AB\nLine 2: C'
}

fn test_render_supports_literal_delimiter_escapes() ! {
	source := 'literal open: {{{{, literal close: }}}}, value: {{ name }}'
	rendered := render(&source, [TemplateVariable{'name', 'Codex'}])!
	assert rendered == 'literal open: {{, literal close: }}, value: Codex'
}

fn test_parse_errors_when_placeholder_is_empty() {
	source := 'Hello, {{   }}.'
	if _ := Template.parse(&source) {
		assert false, 'expected an empty placeholder error'
	} else {
		assert err is TemplateParseError
		assert err as TemplateParseError == TemplateParseError{ kind: .empty_placeholder, start: 7 }
	}
}

fn test_parse_errors_when_placeholder_is_unterminated() {
	source := 'Hello, {{ name.'
	if _ := Template.parse(&source) {
		assert false, 'expected an unterminated placeholder error'
	} else {
		assert err is TemplateParseError
		assert err as TemplateParseError == TemplateParseError{ kind: .unterminated_placeholder, start: 7 }
	}
}

fn test_parse_errors_when_placeholder_is_nested() {
	source := 'Hello, {{ outer {{ inner }} }}.'
	if _ := Template.parse(&source) {
		assert false, 'expected a nested placeholder error'
	} else {
		assert err is TemplateParseError
		assert err as TemplateParseError == TemplateParseError{ kind: .nested_placeholder, start: 7 }
	}
}

fn test_parse_errors_when_closing_delimiter_is_unmatched() {
	source := 'Hello, }} world.'
	if _ := Template.parse(&source) {
		assert false, 'expected an unmatched closing delimiter error'
	} else {
		assert err is TemplateParseError
		assert err as TemplateParseError == TemplateParseError{ kind: .unmatched_closing_delimiter, start: 7 }
	}
}

fn test_render_errors_when_placeholder_is_missing() ! {
	source := 'Hello, {{ name }}.'
	template := Template.parse(&source)!
	if _ := template.render([]TemplateVariable{}) {
		assert false, 'expected a missing value error'
	} else {
		assert err is TemplateRenderError
		assert err as TemplateRenderError == TemplateRenderError{ kind: .missing_value, name: 'name' }
	}
}

fn test_render_errors_when_extra_value_is_provided() ! {
	source := 'Hello, {{ name }}.'
	template := Template.parse(&source)!
	if _ := template.render([TemplateVariable{'name', 'Codex'}, TemplateVariable{'unused', 'extra'}]) {
		assert false, 'expected an extra value error'
	} else {
		assert err is TemplateRenderError
		assert err as TemplateRenderError == TemplateRenderError{ kind: .extra_value, name: 'unused' }
	}
}

fn test_render_errors_when_duplicate_value_is_provided() ! {
	source := 'Hello, {{ name }}.'
	template := Template.parse(&source)!
	if _ := template.render([TemplateVariable{'name', 'Codex'}, TemplateVariable{'name', 'other'}]) {
		assert false, 'expected a duplicate value error'
	} else {
		assert err is TemplateRenderError
		assert err as TemplateRenderError == TemplateRenderError{ kind: .duplicate_value, name: 'name' }
	}
}

fn test_render_function_wraps_parse_errors() {
	source := 'Hello, }} world.'
	if _ := render(&source, [TemplateVariable{'name', 'Codex'}]) {
		assert false, 'expected a wrapped parse error'
	} else {
		assert err is TemplateError
		assert err as TemplateError == TemplateError.from_parse(TemplateParseError{ kind: .unmatched_closing_delimiter, start: 7 })
	}
}

fn test_render_function_wraps_render_errors() {
	source := 'Hello, {{ name }}.'
	if _ := render(&source, [TemplateVariable{'extra', 'Codex'}]) {
		assert false, 'expected a wrapped render error'
	} else {
		assert err is TemplateError
		assert err as TemplateError == TemplateError.from_render(TemplateRenderError{ kind: .missing_value, name: 'name' })
	}
}
