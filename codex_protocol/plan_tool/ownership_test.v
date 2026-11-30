module plan_tool

fn owned(text string) string {
	$if ownership ? {
		return text.to_owned()
	}
	return text.clone()
}

struct StatusFormatter {
mut:
	names []string
	fail  bool
}

fn (mut formatter StatusFormatter) write_str(name &string) ! {
	if formatter.fail { return error('formatter failed') }
	formatter.names << name.clone()
}

struct ItemFormatter {
mut:
	values []string
	fail   bool
}

fn (mut formatter ItemFormatter) debug_struct_field2_finish(type_name &string, step_name &string, step &string, status_name &string, status &StepStatus) ! {
	if formatter.fail { return error('formatter failed') }
	formatter.values << type_name.clone()
	formatter.values << step_name.clone()
	formatter.values << step.clone()
	formatter.values << status_name.clone()
	mut status_formatter := StatusFormatter{}
	status.debug_fmt(mut status_formatter)!
	formatter.values << status_formatter.names[0].clone()
}

struct UpdateFormatter {
mut:
	values []string
	fail   bool
}

fn (mut formatter UpdateFormatter) debug_struct_field2_finish(type_name &string, explanation_name &string, explanation &BorrowedPlanExplanation, plan_name &string, plan &[]PlanItemArg) ! {
	if formatter.fail { return error('formatter failed') }
	formatter.values << type_name.clone()
	formatter.values << explanation_name.clone()
	if value := explanation.owner.explanation {
		formatter.values << value.clone()
	} else {
		formatter.values << 'None'
	}
	formatter.values << plan_name.clone()
	for index in 0 .. plan.len {
		formatter.values << plan[index].step.clone()
	}
}

fn test_clone_codecs_and_debug_retain_borrowed_heap_owners() ! {
	args := UpdatePlanArgs{
		explanation: owned('because')
		plan:        [
			PlanItemArg{ step: owned('first'), status: .completed },
			PlanItemArg{ step: owned('second'), status: .in_progress },
		]
	}
	for _ in 0 .. 2 {
		copy := args.clone()
		assert copy.explanation or { panic('missing explanation') } == 'because'
		assert copy.plan[0].step == 'first'
		assert copy.plan[1].step == 'second'
		wire := args.serialize_json()!
		for _ in 0 .. 2 {
			restored := UpdatePlanArgs.deserialize_json(&wire)!
			assert restored.serialize_json()! == wire
		}
		assert wire.len > 0
		mut item_formatter := ItemFormatter{}
		args.plan[0].debug_fmt(mut item_formatter)!
		assert item_formatter.values == ['PlanItemArg', 'step', 'first', 'status', 'Completed']
		mut update_formatter := UpdateFormatter{}
		args.debug_fmt(mut update_formatter)!
		assert update_formatter.values == ['UpdatePlanArgs', 'explanation', 'because', 'plan',
			'first', 'second']
	}
	assert args.explanation or { panic('missing explanation') } == 'because'
	assert args.plan[0].step == 'first'
	assert args.plan[1].step == 'second'
	assert args.plan[0].status == .completed
	assert args.plan[1].status == .in_progress
	without_explanation := UpdatePlanArgs{ plan: [PlanItemArg{ step: owned('first'), status: .pending }] }
	copy := without_explanation.clone()
	assert copy.explanation == none
	mut formatter := UpdateFormatter{}
	without_explanation.debug_fmt(mut formatter)!
	assert formatter.values == ['UpdatePlanArgs', 'explanation', 'None', 'plan', 'first']
	assert without_explanation.plan[0].step == 'first'
}

fn test_debug_preserves_source_variant_names_and_formatter_errors() ! {
	for index, status in [StepStatus.pending, .in_progress, .completed] {
		mut formatter := StatusFormatter{}
		status.debug_fmt(mut formatter)!
		assert formatter.names == [['Pending'], ['InProgress'], ['Completed']][index]
		assert status.clone() == status
		mut failing := StatusFormatter{ fail: true }
		if _ := status.debug_fmt(mut failing) {
			assert false
		} else {
			assert err.msg() == 'formatter failed'
		}
	}
	item := PlanItemArg{ step: owned('task'), status: .pending }
	mut item_formatter := ItemFormatter{ fail: true }
	if _ := item.debug_fmt(mut item_formatter) {
		assert false
	} else {
		assert err.msg() == 'formatter failed'
	}
	args := UpdatePlanArgs{ plan: [item.clone()] }
	mut update_formatter := UpdateFormatter{ fail: true }
	if _ := args.debug_fmt(mut update_formatter) {
		assert false
	} else {
		assert err.msg() == 'formatter failed'
	}
	assert item.step == 'task'
	assert args.plan[0].step == 'task'
}
