module plan_tool

import json2

// plan_tool.rs has no hand-written tests. These exercise its concrete derived
// wire contract, including serde's sequence visitors and deny_unknown_fields.
struct StatusEnvelope {
	status StepStatus
}

struct PlanEnvelope {
	update UpdatePlanArgs
}

struct CodecFailure {
	input    string
	expected string
}

fn test_status_names_and_unit_payloads_match_the_source_derive() ! {
	for index, status in [StepStatus.pending, .in_progress, .completed] {
		name := ['pending', 'in_progress', 'completed'][index]
		quoted := '"${name}"'
		mapped := '{${quoted}:null}'
		assert status.serialize_json()! == quoted
		assert StepStatus.deserialize_json(&quoted)! == status
		assert StepStatus.deserialize_json(&mapped)! == status
		assert json2.encode(StatusEnvelope{ status: status }) == '{"status":${quoted}}'
	}
	for input in ['"Pending"', '"in-progress"', '"done"', '""'] {
		if _ := StepStatus.deserialize_json(&input) {
			assert false, input
		} else {
			assert err.msg().contains('unknown variant')
		}
	}
	for input in ['null', '0', 'false', '[]', '{}', '{"pending":null,"completed":null}'] {
		if _ := StepStatus.deserialize_json(&input) {
			assert false, input
		}
	}
	input := '{"pending":false,"completed":null}'
	if _ := StepStatus.deserialize_json(&input) {
		assert false
	} else {
		assert err.msg() == 'invalid type: boolean `false`, expected unit'
	}
}

fn test_plan_item_map_and_sequence_retain_owned_step_and_status() ! {
	for input in ['{"step":"check \\"quoted\\" é","status":"in_progress"}',
		'{"status":{"in_progress":null},"step":"check \\"quoted\\" é"}',
		'["check \\"quoted\\" é","in_progress"]'] {
		item := PlanItemArg.deserialize_json(&input)!
		assert item.step == 'check "quoted" é'
		assert item.status == .in_progress
		encoded := item.serialize_json()!
		assert encoded == '{"step":"check \\"quoted\\" é","status":"in_progress"}'
		assert json2.encode(item) == encoded
	}
}

fn test_plan_item_rejects_unknown_duplicate_missing_and_invalid_fields() {
	for fixture in [
		CodecFailure{ input: '{}', expected: 'missing field `step`' },
		CodecFailure{ input: '{"step":"a"}', expected: 'missing field `status`' },
		CodecFailure{ input: '{"status":"pending"}', expected: 'missing field `step`' },
		CodecFailure{ input: '{"extra":0}', expected: 'unknown field `extra`, expected `step` or `status`' },
		CodecFailure{ input: '{"step":"a","step":"b","status":"pending"}', expected: 'duplicate field `step`' },
		CodecFailure{ input: '{"step":"a","status":"pending","status":"completed"}', expected: 'duplicate field `status`' },
		CodecFailure{ input: '{"step":null,"status":"pending"}', expected: 'invalid type: null, expected a string' },
		CodecFailure{ input: '{"step":"a","status":"done"}', expected: 'unknown variant `done`, expected one of `pending`, `in_progress`, `completed`' },
		CodecFailure{ input: '[]', expected: 'invalid length 0, expected struct PlanItemArg with 2 elements' },
		CodecFailure{ input: '["a"]', expected: 'invalid length 1, expected struct PlanItemArg with 2 elements' },
		CodecFailure{ input: '["a","pending",null]', expected: 'trailing characters' },
		CodecFailure{ input: 'false', expected: 'invalid type: boolean `false`, expected struct PlanItemArg' },
	] {
		if _ := PlanItemArg.deserialize_json(&fixture.input) {
			assert false, fixture.input
		} else {
			assert err.msg() == fixture.expected
		}
	}
}

fn test_update_default_explanation_is_serialized_as_null_and_plan_is_required() ! {
	for input in ['{"plan":[]}', '{"explanation":null,"plan":[]}', '[null,[]]'] {
		args := UpdatePlanArgs.deserialize_json(&input)!
		assert args.explanation == none
		assert args.plan.len == 0
		assert args.serialize_json()! == '{"explanation":null,"plan":[]}'
		assert json2.encode(PlanEnvelope{ update: args.clone() }) == '{"update":{"explanation":null,"plan":[]}}'
	}
	for input in [
		'{"plan":[{"step":"a","status":"completed"},{"step":"b","status":"in_progress"},{"step":"c","status":"pending"}],"explanation":"next\\nstep"}',
		'["next\\nstep",[["a","completed"],["b","in_progress"],["c","pending"]]]',
	] {
		args := UpdatePlanArgs.deserialize_json(&input)!
		assert args.explanation or { panic('missing explanation') } == 'next\nstep'
		assert args.plan.len == 3
		assert args.plan[0].step == 'a'
		assert args.plan[0].status == .completed
		assert args.plan[1].step == 'b'
		assert args.plan[1].status == .in_progress
		assert args.plan[2].step == 'c'
		assert args.plan[2].status == .pending
		assert args.serialize_json()! == '{"explanation":"next\\nstep","plan":[{"step":"a","status":"completed"},{"step":"b","status":"in_progress"},{"step":"c","status":"pending"}]}'
	}
}

fn test_update_rejects_unknown_duplicate_missing_and_invalid_fields() {
	for fixture in [
		CodecFailure{ input: '{}', expected: 'missing field `plan`' },
		CodecFailure{ input: '{"explanation":"why"}', expected: 'missing field `plan`' },
		CodecFailure{ input: '{"extra":0}', expected: 'unknown field `extra`, expected `explanation` or `plan`' },
		CodecFailure{ input: '{"plan":[],"extra":0}', expected: 'unknown field `extra`, expected `explanation` or `plan`' },
		CodecFailure{ input: '{"explanation":null,"explanation":"why","plan":[]}', expected: 'duplicate field `explanation`' },
		CodecFailure{ input: '{"plan":[],"plan":[]}', expected: 'duplicate field `plan`' },
		CodecFailure{ input: '{"explanation":false,"plan":[]}', expected: 'invalid type: boolean `false`, expected a string' },
		CodecFailure{ input: '{"plan":null}', expected: 'invalid type: null, expected a sequence' },
		CodecFailure{ input: '{"plan":{}}', expected: 'invalid type: map, expected a sequence' },
		CodecFailure{ input: '{"plan":[{"step":"a","status":"pending","extra":0}]}', expected: 'unknown field `extra`, expected `step` or `status`' },
		CodecFailure{ input: '[]', expected: 'invalid length 1, expected struct UpdatePlanArgs with 2 elements' },
		CodecFailure{ input: '[null]', expected: 'invalid length 1, expected struct UpdatePlanArgs with 2 elements' },
		CodecFailure{ input: '[null,[],null]', expected: 'trailing characters' },
		CodecFailure{ input: 'null', expected: 'invalid type: null, expected struct UpdatePlanArgs' },
	] {
		if _ := UpdatePlanArgs.deserialize_json(&fixture.input) {
			assert false, fixture.input
		} else {
			assert err.msg() == fixture.expected
		}
	}
}

fn test_all_derived_string_visitors_reject_invalid_utf8() {
	invalid := '"' + [u8(0xff)].bytestr() + '"'
	for input in [invalid, '{${invalid}:null}'] {
		if _ := StepStatus.deserialize_json(&input) {
			assert false
		}
	}
	for input in ['{"step":${invalid},"status":"pending"}', '{${invalid}:null}'] {
		if _ := PlanItemArg.deserialize_json(&input) {
			assert false
		}
	}
	for input in ['{"explanation":${invalid},"plan":[]}', '{${invalid}:null}'] {
		if _ := UpdatePlanArgs.deserialize_json(&input) {
			assert false
		}
	}
}
