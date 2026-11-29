module plan_tool

import encoding.utf8
import serde_json

// serde_derive 1.0.228's Serialize expansion preserves declaration order and
// snake_case status names. No skip_serializing_if applies to explanation.
pub fn (status &StepStatus) serialize_json() !string {
	name := match *status {
		.pending { 'pending' }
		.in_progress { 'in_progress' }
		.completed { 'completed' }
	}
	return serde_json.quote_string(&name)
}

pub fn (item &PlanItemArg) serialize_json() !string {
	return '{"step":${serde_json.quote_string(&item.step)},"status":${item.status.serialize_json()!}}'
}

pub fn (args &UpdatePlanArgs) serialize_json() !string {
	mut explanation := 'null'
	if value := args.explanation { explanation = serde_json.quote_string(&value) }
	mut plan := []string{cap: args.plan.len}
	for index in 0 .. args.plan.len {
		plan << args.plan[index].serialize_json()!
	}
	return '{"explanation":${explanation},"plan":[' + plan.join(',') + ']}'
}

// V's concrete custom JSON hooks retain the source representation when nested.
pub fn (item &PlanItemArg) to_json() string {
	return item.serialize_json() or { panic(err) }
}

pub fn (args &UpdatePlanArgs) to_json() string {
	return args.serialize_json() or { panic(err) }
}

// The source unit-enum visitor accepts a string or one object entry with a null
// payload. Its variant names are case-sensitive and have no catch-all variant.
pub fn StepStatus.deserialize_json(text &string) !StepStatus {
	value := serde_json.raw_json_value(text)!
	if value.text.starts_with('"') {
		name := deserialize_string(&value)!
		return step_status_from_name(&name)
	}
	if !value.text.starts_with('{') { return error('expected value') }
	fields := value.object_fields()!
	if fields.len == 0 { return error('expected value') }
	field := &fields[0]
	validate_utf8(&field.name)!
	status := step_status_from_name(&field.name)!
	if field.value.text != 'null' {
		return error('invalid type: ${field.value.unexpected()}, expected unit')
	}
	if fields.len != 1 { return error('expected value') }
	return status
}

fn step_status_from_name(name &string) !StepStatus {
	return match *name {
		'pending' { StepStatus.pending }
		'in_progress' { StepStatus.in_progress }
		'completed' { StepStatus.completed }
		else {
			return error('unknown variant `${*name}`, expected one of `pending`, `in_progress`, `completed`')
		}
	}
}

// serde_derive/de/struct_.rs emits both map and sequence visitors. The map
// rejects unknown and duplicate fields; required fields are checked in source
// declaration order. The existing raw JSON adapter validates full syntax first,
// so malformed-input error precedence and source positions remain its boundary.
pub fn PlanItemArg.deserialize_json(text &string) !PlanItemArg {
	value := serde_json.raw_json_value(text)!
	if value.text.starts_with('[') {
		sequence := value.sequence_values()!
		if sequence.len == 0 {
			return error('invalid length 0, expected struct PlanItemArg with 2 elements')
		}
		step := deserialize_string(&sequence[0])!
		if sequence.len == 1 {
			return error('invalid length 1, expected struct PlanItemArg with 2 elements')
		}
		status := StepStatus.deserialize_json(&sequence[1].text)!
		if sequence.len > 2 { return error('trailing characters') }
		return PlanItemArg{ step: step, status: status }
	}
	if !value.text.starts_with('{') {
		return error('invalid type: ${value.unexpected()}, expected struct PlanItemArg')
	}
	fields := value.object_fields()!
	mut step := ''
	mut step_seen := false
	mut status := StepStatus.pending
	mut status_seen := false
	for index in 0 .. fields.len {
		field := &fields[index]
		validate_utf8(&field.name)!
		match field.name {
			'step' {
				if step_seen { return error('duplicate field `step`') }
				step = deserialize_string(&field.value)!
				step_seen = true
			}
			'status' {
				if status_seen { return error('duplicate field `status`') }
				status = StepStatus.deserialize_json(&field.value.text)!
				status_seen = true
			}
			else { return error('unknown field `${field.name}`, expected `step` or `status`') }
		}
	}
	if !step_seen { return error('missing field `step`') }
	if !status_seen { return error('missing field `status`') }
	return PlanItemArg{ step: step, status: status }
}

pub fn UpdatePlanArgs.deserialize_json(text &string) !UpdatePlanArgs {
	value := serde_json.raw_json_value(text)!
	if value.text.starts_with('[') {
		sequence := value.sequence_values()!
		mut explanation := ?string(none)
		if sequence.len > 0 && sequence[0].text != 'null' {
			explanation = deserialize_string(&sequence[0])!
		}
		// #[serde(default)] allows an absent first sequence element. The next
		// required field still reports its own source index, including for [].
		if sequence.len < 2 {
			return error('invalid length 1, expected struct UpdatePlanArgs with 2 elements')
		}
		plan := deserialize_plan(&sequence[1])!
		if sequence.len > 2 { return error('trailing characters') }
		return UpdatePlanArgs{ explanation: explanation, plan: plan }
	}
	if !value.text.starts_with('{') {
		return error('invalid type: ${value.unexpected()}, expected struct UpdatePlanArgs')
	}
	fields := value.object_fields()!
	mut explanation := ?string(none)
	mut explanation_seen := false
	mut plan := []PlanItemArg{}
	mut plan_seen := false
	for index in 0 .. fields.len {
		field := &fields[index]
		validate_utf8(&field.name)!
		match field.name {
			'explanation' {
				if explanation_seen { return error('duplicate field `explanation`') }
				if field.value.text != 'null' {
					explanation = deserialize_string(&field.value)!
				}
				explanation_seen = true
			}
			'plan' {
				if plan_seen { return error('duplicate field `plan`') }
				plan = deserialize_plan(&field.value)!
				plan_seen = true
			}
			else { return error('unknown field `${field.name}`, expected `explanation` or `plan`') }
		}
	}
	if !plan_seen { return error('missing field `plan`') }
	return UpdatePlanArgs{ explanation: explanation, plan: plan }
}

// The Vec<PlanItemArg> visitor requires a sequence and retains its item order.
fn deserialize_plan(value &serde_json.RawJsonValue) ![]PlanItemArg {
	values := value.sequence_values()!
	mut plan := []PlanItemArg{cap: values.len}
	for index in 0 .. values.len {
		plan << PlanItemArg.deserialize_json(&values[index].text)!
	}
	return plan
}

fn deserialize_string(value &serde_json.RawJsonValue) !string {
	text := value.string_owned()!
	validate_utf8(&text)!
	return text
}

fn validate_utf8(text &string) ! {
	if !utf8.validate(text.str, text.len) { return error('invalid unicode code point') }
}
