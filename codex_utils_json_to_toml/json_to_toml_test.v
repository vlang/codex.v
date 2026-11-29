module codex_utils_json_to_toml

import serde_json
import toml

// The six tests from codex-rs/utils/json-to-toml/src/lib.rs. json! is mapped
// to the corresponding owned serde_json Value constructors.
fn test_json_number_to_toml() {
	json_value := serde_json.Value.from_number(serde_json.Number.from_i64(123))
	assert toml.Any(i64(123)) == json_to_toml(json_value)
}

fn test_json_array_to_toml() {
	json_value := serde_json.Value.array_value([
		serde_json.Value.boolean(true),
		serde_json.Value.from_number(serde_json.Number.from_i64(1)),
	])
	assert toml.Any([toml.Any(true), toml.Any(i64(1))]) == json_to_toml(json_value)
}

fn test_json_bool_to_toml() {
	json_value := serde_json.Value.boolean(false)
	assert toml.Any(false) == json_to_toml(json_value)
}

fn test_json_float_to_toml() {
	json_value := serde_json.Value.from_number(serde_json.Number.from_f64(1.25) or { panic('finite JSON float') })
	assert toml.Any(f64(1.25)) == json_to_toml(json_value)
}

fn test_json_null_to_toml() {
	json_value := serde_json.Value{}
	assert toml.Any('') == json_to_toml(json_value)
}

fn test_json_object_nested() {
	json_value := serde_json.Value.object({
		'outer': serde_json.Value.object({
			'inner': serde_json.Value.from_number(serde_json.Number.from_i64(2))
		})
	})
	mut inner := map[string]toml.Any{}
	inner['inner'] = toml.Any(i64(2))
	mut outer := map[string]toml.Any{}
	outer['outer'] = toml.Any(inner)
	expected := toml.Any(outer)
	assert json_to_toml(json_value) == expected
}
