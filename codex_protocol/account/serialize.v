module account

import encoding.utf8
import serde_json

// The source's Serialize derive calls serialize_unit_variant with these exact
// lowercase names and explicit renames, including Unknown -> "unknown".
pub fn (plan PlanType) serialize_json() !string {
	name := plan.wire_name()
	return serde_json.quote_string(&name)
}

fn (plan PlanType) wire_name() string {
	return match plan {
		.free { 'free' }
		.go { 'go' }
		.plus { 'plus' }
		.pro { 'pro' }
		.pro_lite { 'prolite' }
		.team { 'team' }
		.self_serve_business_pro_lite { 'self_serve_business_prolite' }
		.self_serve_business_usage_based { 'self_serve_business_usage_based' }
		.business { 'business' }
		.ent26 { 'ent26' }
		.enterprise_cbp_automation { 'enterprise_cbp_automation' }
		.enterprise_cbp_usage_based { 'enterprise_cbp_usage_based' }
		.enterprise { 'enterprise' }
		.edu { 'edu' }
		.edu_plus { 'edu_plus' }
		.edu_pro { 'edu_pro' }
		.unknown { 'unknown' }
	}
}

// Serde 1.0.228's externally tagged unit-enum derive uses a case-sensitive
// variant identifier and maps its unrecognized strings to #[serde(other)].
// serde_json 1.0.149 accepts strings or single-entry maps with a null payload.
pub fn PlanType.deserialize_json(text &string) !PlanType {
	value := serde_json.raw_json_value(text)!
	if value.text[0] == `"` {
		name := value.string_owned()!
		if !utf8.validate(name.str, name.len) {
			return error('invalid unicode code point')
		}
		return plan_from_wire_name(&name)
	}
	if value.text[0] != `{` { return error('expected value') }
	fields := value.object_fields()!
	if fields.len == 0 { return error('expected value') }
	field := &fields[0]
	if !utf8.validate(field.name.str, field.name.len) {
		return error('invalid unicode code point')
	}
	plan := plan_from_wire_name(&field.name)
	if field.value.text != 'null' {
		return error('invalid type: ${field.value.unexpected()}, expected unit')
	}
	// The enum visitor consumes its unit payload before serde_json checks the
	// closing object delimiter, so an invalid first payload precedes this error.
	if fields.len != 1 { return error('expected value') }
	return plan
}

fn plan_from_wire_name(name &string) PlanType {
	return match *name {
		'free' { PlanType.free }
		'go' { PlanType.go }
		'plus' { PlanType.plus }
		'pro' { PlanType.pro }
		'prolite' { PlanType.pro_lite }
		'team' { PlanType.team }
		'self_serve_business_prolite' { PlanType.self_serve_business_pro_lite }
		'self_serve_business_usage_based' { PlanType.self_serve_business_usage_based }
		'business' { PlanType.business }
		'ent26' { PlanType.ent26 }
		'enterprise_cbp_automation' { PlanType.enterprise_cbp_automation }
		'enterprise_cbp_usage_based' { PlanType.enterprise_cbp_usage_based }
		'enterprise' { PlanType.enterprise }
		'edu' { PlanType.edu }
		'edu_plus' { PlanType.edu_plus }
		'edu_pro' { PlanType.edu_pro }
		else { PlanType.unknown }
	}
}
