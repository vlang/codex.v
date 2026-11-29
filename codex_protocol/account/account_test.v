module account

import codex_protocol.auth

fn test_business_plan_types_use_expected_wire_names() ! {
	assert PlanType.self_serve_business_pro_lite.serialize_json()! == '"self_serve_business_prolite"'
	assert PlanType.self_serve_business_usage_based.serialize_json()! == '"self_serve_business_usage_based"'
	assert PlanType.enterprise_cbp_usage_based.serialize_json()! == '"enterprise_cbp_usage_based"'
	assert PlanType.enterprise_cbp_automation.serialize_json()! == '"enterprise_cbp_automation"'
	assert PlanType.ent26.serialize_json()! == '"ent26"'
	assert PlanType.pro_lite.serialize_json()! == '"prolite"'

	pro_lite := '"self_serve_business_prolite"'
	usage_based := '"self_serve_business_usage_based"'
	prolite := '"prolite"'
	enterprise_usage_based := '"enterprise_cbp_usage_based"'
	enterprise_automation := '"enterprise_cbp_automation"'
	ent26 := '"ent26"'
	assert PlanType.deserialize_json(&pro_lite)! == .self_serve_business_pro_lite
	assert PlanType.deserialize_json(&usage_based)! == .self_serve_business_usage_based
	assert PlanType.deserialize_json(&prolite)! == .pro_lite
	assert PlanType.deserialize_json(&enterprise_usage_based)! == .enterprise_cbp_usage_based
	assert PlanType.deserialize_json(&enterprise_automation)! == .enterprise_cbp_automation
	assert PlanType.deserialize_json(&ent26)! == .ent26
}

fn test_plan_family_helpers_group_business_variants_with_existing_plans() {
	assert PlanType.team.is_team_like() == true
	assert PlanType.self_serve_business_pro_lite.is_team_like() == true
	assert PlanType.self_serve_business_usage_based.is_team_like() == true
	assert PlanType.business.is_team_like() == false
	assert PlanType.ent26.is_team_like() == false

	assert PlanType.business.is_business_like() == true
	assert PlanType.ent26.is_business_like() == true
	assert PlanType.enterprise_cbp_automation.is_business_like() == true
	assert PlanType.enterprise_cbp_usage_based.is_business_like() == true
	assert PlanType.team.is_business_like() == false
}

fn test_workspace_account_helper_includes_business_workspace_plans() {
	assert PlanType.team.is_workspace_account() == true
	assert PlanType.self_serve_business_pro_lite.is_workspace_account() == true
	assert PlanType.self_serve_business_usage_based.is_workspace_account() == true
	assert PlanType.business.is_workspace_account() == true
	assert PlanType.ent26.is_workspace_account() == true
	assert PlanType.enterprise_cbp_automation.is_workspace_account() == true
	assert PlanType.enterprise_cbp_usage_based.is_workspace_account() == true
	assert PlanType.enterprise.is_workspace_account() == true
	assert PlanType.edu.is_workspace_account() == true
	assert PlanType.edu_plus.is_workspace_account() == true
	assert PlanType.edu_pro.is_workspace_account() == true
	assert PlanType.pro.is_workspace_account() == false
}

fn test_auth_plan_type_converts_to_account_plan_type() {
	assert PlanType.from_auth_plan_type(auth.PlanType(auth.KnownPlan.self_serve_business_pro_lite)) == .self_serve_business_pro_lite
	assert PlanType.from_auth_plan_type(auth.PlanType(auth.KnownPlan.enterprise_cbp_usage_based)) == .enterprise_cbp_usage_based
	assert PlanType.from_auth_plan_type(auth.PlanType(auth.KnownPlan.enterprise_cbp_automation)) == .enterprise_cbp_automation
	assert PlanType.from_auth_plan_type(auth.PlanType(auth.KnownPlan.ent26)) == .ent26
	assert PlanType.from_auth_plan_type(auth.PlanType(auth.KnownPlan.enterprise)) == .enterprise
	assert PlanType.from_auth_plan_type(auth.PlanType(auth.UnknownPlan{ value: 'mystery-tier'.clone() })) == .unknown
}
