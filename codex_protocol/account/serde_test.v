module account

import json2
import serde_json

struct PlanEnvelope {
	plan PlanType
}

fn test_serde_other_preserves_case_sensitive_account_names() ! {
	for name in ['future-tier', 'FREE', 'education', 'hc', 'pro_lite', '', 'édu', 'unknown'] {
		text := serde_json.quote_string(&name)
		assert PlanType.deserialize_json(&text)! == .unknown
		object := '{${text}:null}'
		assert PlanType.deserialize_json(&object)! == .unknown
	}
	assert PlanType.unknown.serialize_json()! == '"unknown"'
	assert json2.encode(PlanEnvelope{ plan: .self_serve_business_pro_lite }) == '{"plan":"self_serve_business_prolite"}'
	assert PlanEnvelope{}.plan == PlanType.default()
	assert PlanType.default() == .free
	assert PlanType.free.clone() == .free
}

fn test_serde_externally_tagged_unit_maps_require_one_null_payload() ! {
	text := '{"prolite":null}'
	assert PlanType.deserialize_json(&text)! == .pro_lite
	for invalid in ['{}', 'null', '42', 'false', '[]', '["free"]', '{"free":null,"free":null}',
		'{"free":null,"pro":null}', '{"free":{}}', '{"free":[]}', '{"free":false}', '{"free":0}',
		'{"free":""}', '{"future-tier":0}'] {
		if _ := PlanType.deserialize_json(&invalid) {
			assert false, 'invalid unit enum accepted: ${invalid}'
		}
	}
	invalid_first := '{"free":false,"other":null}'
	if _ := PlanType.deserialize_json(&invalid_first) {
		assert false
	} else {
		assert err.msg() == 'invalid type: boolean `false`, expected unit'
	}
}

fn test_serde_account_variant_names_reject_invalid_utf8_and_surrogates() {
	invalid_utf8 := [u8(`"`), 255, `"`].bytestr()
	invalid_name := '{${invalid_utf8}:null}'
	for invalid in [invalid_utf8, invalid_name, '"\\ud800"', '{"\\ud800":null}'] {
		if _ := PlanType.deserialize_json(&invalid) {
			assert false, 'variant identifiers must be UTF-8'
		}
	}
}
