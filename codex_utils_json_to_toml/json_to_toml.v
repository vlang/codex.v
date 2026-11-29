module codex_utils_json_to_toml

import serde_json
import toml

// Translated from codex-rs/utils/json-to-toml/src/lib.rs at
// 8e694e955ae02ca737230a5468c55d5847074072.
// toml::Value is represented by V's toml.Any: String/string, Boolean/bool,
// Integer/i64, Float/f64, Array/[]Any, and Table/map[string]Any. The workspace
// enables toml 0.9.11's preserve_order in config and agent-roles, so both the
// source table and V map retain the consumed JSON object's insertion order.

// Convert a serde_json::Value into a semantically equivalent toml::Value.
pub fn json_to_toml(v serde_json.Value) toml.Any {
	value := v.into_variant()
	return match value {
		serde_json.Null { toml.Any('') }
		bool { toml.Any(value) }
		serde_json.Number {
			if i := value.as_i64() {
				toml.Any(i)
			} else if f := value.as_f64() {
				toml.Any(f)
			} else {
				toml.Any(value.to_string())
			}
		}
		string { toml.Any(value) }
		serde_json.Array {
			mut arr := value.into_iter()
			mut converted := []toml.Any{}
			for {
				item := arr.next() or { break }
				converted << json_to_toml(item)
			}
			toml.Any(converted)
		}
		serde_json.Map {
			mut entries := value.into_iter()
			mut tbl := map[string]toml.Any{}
			for {
				entry := entries.next() or { break }
				// V's native map copies its owned key storage on insertion;
				// Rust's Table::from_iter moves the key. The value is consumed.
				tbl[entry.key] = json_to_toml(entry.value)
			}
			toml.Any(tbl)
		}
	}
}
