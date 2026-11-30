module plan_tool

// Explicit expansions of the source Clone derives. V's allocation-free enum
// representation is a value; resource-bearing fields clone at the Rust boundary.
pub fn (status &StepStatus) clone() StepStatus {
	return *status
}

pub fn (item &PlanItemArg) clone() PlanItemArg {
	return PlanItemArg{ step: item.step.clone(), status: item.status.clone() }
}

pub fn (args &UpdatePlanArgs) clone() UpdatePlanArgs {
	mut explanation := ?string(none)
	if value := args.explanation { explanation = value.clone() }
	mut plan := []PlanItemArg{cap: args.plan.len}
	for index in 0 .. args.plan.len {
		plan << args.plan[index].clone()
	}
	return UpdatePlanArgs{ explanation: explanation, plan: plan }
}

// Debug uses the Rust variant spellings and delegates to the caller's formatter.
pub fn (status &StepStatus) debug_fmt[F](mut formatter F) ! {
	name := match *status {
		.pending { 'Pending' }
		.in_progress { 'InProgress' }
		.completed { 'Completed' }
	}
	formatter.write_str(&name)!
}

pub fn (item &PlanItemArg) debug_fmt[F](mut formatter F) ! {
	type_name := 'PlanItemArg'
	step_name := 'step'
	status_name := 'status'
	formatter.debug_struct_field2_finish(&type_name, &step_name, &item.step, &status_name,
		&item.status)!
}

// Owner-retaining view of Debug's &Option<String>; V does not reliably retain
// a borrowed resource-bearing Option through a direct &?string reference.
pub struct BorrowedPlanExplanation {
pub:
	owner &UpdatePlanArgs
}

pub fn (args &UpdatePlanArgs) debug_fmt[F](mut formatter F) ! {
	type_name := 'UpdatePlanArgs'
	explanation_name := 'explanation'
	plan_name := 'plan'
	explanation := BorrowedPlanExplanation{ owner: args }
	formatter.debug_struct_field2_finish(&type_name, &explanation_name, &explanation,
		&plan_name, &args.plan)!
}
