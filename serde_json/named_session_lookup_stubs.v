module serde_json

// serde_json 1.0.149 at 4f6dbfac79647d032b0997b5ab73022340c6dab7:
// src/value/mod.rs (accessors and derived Clone/Eq), src/value/from.rs,
// src/value/index.rs, and src/map.rs. Selected owned/borrowed Value operations;
// this does not implement the complete generic Serde trait ecosystem.

// serde_json::Value::Array consumes owned JSON values for rollout fixtures.
pub fn Value.array_value(values []Value) Value {
	return Value{ kind: .array, children: values }
}
