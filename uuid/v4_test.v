module uuid

// Source: uuid 1.20.0 src/v4.rs::tests.
fn test_v4_new() {
	value := Uuid.new_v4()
	assert value.get_version() or { panic('version') } == Version.random
	assert value.get_variant() == Variant.rfc4122
}

fn test_v4_get_version() {
	value := Uuid.new_v4()
	assert value.get_version() or { panic('version') } == Version.random
	assert value.get_version_num() == 4
}
