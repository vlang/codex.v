module account

import codex_protocol.auth

// Translated from protocol/src/account.rs at Codex
// 8e694e955ae02ca737230a5468c55d5847074072.
// The JsonSchema and TS derives describe the same lowercase names and explicit
// renames as the Serialize/Deserialize implementation in serialize.v. The schema
// and TypeScript generator runtimes are not part of this translated owner.
pub enum PlanType {
	free
	go
	plus
	pro
	pro_lite  @[json: 'prolite']
	team
	self_serve_business_pro_lite  @[json: 'self_serve_business_prolite']
	self_serve_business_usage_based
	business
	ent26
	enterprise_cbp_automation
	enterprise_cbp_usage_based
	enterprise
	edu
	edu_plus
	edu_pro
	unknown
}

// Account state returned by a model provider before it is adapted to an app-facing wire type.
pub type ProviderAccount = ApiKeyAccount | ChatgptAccount | AmazonBedrockAccount

// V sum-type variants use named payload structs for the source enum's variants.
pub struct ApiKeyAccount {}

pub struct ChatgptAccount {
pub:
	email     ?string
	plan_type PlanType
}

pub struct AmazonBedrockAccount {
pub:
	uses_codex_managed_credentials bool
}

pub fn (plan PlanType) is_team_like() bool {
	return plan in [.team, .self_serve_business_pro_lite, .self_serve_business_usage_based]
}

pub fn (plan PlanType) is_business_like() bool {
	return plan in [.business, .ent26, .enterprise_cbp_automation, .enterprise_cbp_usage_based]
}

// Groups education plans by workspace capabilities without losing their SKU identity.
pub fn (plan PlanType) is_education_like() bool {
	return plan in [.edu, .edu_plus, .edu_pro]
}

pub fn (plan PlanType) is_workspace_account() bool {
	return plan.is_team_like() || plan.is_business_like() || plan.is_education_like()
		|| plan == .enterprise
}

pub fn PlanType.from_auth_plan_type(plan_type auth.PlanType) PlanType {
	return match plan_type {
		auth.KnownPlan { PlanType.from_known_plan(plan_type) }
		auth.UnknownPlan { PlanType.unknown }
	}
}

pub fn PlanType.from_known_plan(plan auth.KnownPlan) PlanType {
	return match plan {
		.free { PlanType.free }
		.go { PlanType.go }
		.plus { PlanType.plus }
		.pro { PlanType.pro }
		.pro_lite { PlanType.pro_lite }
		.team { PlanType.team }
		.self_serve_business_pro_lite { PlanType.self_serve_business_pro_lite }
		.self_serve_business_usage_based { PlanType.self_serve_business_usage_based }
		.business { PlanType.business }
		.ent26 { PlanType.ent26 }
		.enterprise_cbp_automation { PlanType.enterprise_cbp_automation }
		.enterprise_cbp_usage_based { PlanType.enterprise_cbp_usage_based }
		.enterprise { PlanType.enterprise }
		.edu { PlanType.edu }
		.edu_plus { PlanType.edu_plus }
		.edu_pro { PlanType.edu_pro }
	}
}
