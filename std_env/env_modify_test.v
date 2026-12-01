module std_env

import rand
import std_ffi

// These tests are in a separate integration test as they modify the environment,
// and would otherwise cause some other tests to fail.
// Rust source: library/std/tests/env_modify.rs at the std_env pin. The V harness
// supplies its own random alphanumeric fixture generator in place of Rust's
// test_rng; the original ten-character unique-key setup and assertions remain.
fn make_rand_name() std_ffi.OsString {
	name := std_ffi.OsString.from('TEST' + rand.string_from_set('ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789', 10))
	assert var_os_native(&name) == none
	return name
}

fn assert_environment_value(name &std_ffi.OsString, value &string) {
	actual := var_os_native(name) or { panic('expected a native environment value') }
	assert actual.bytes == *value
}

fn test_set_var() {
	name := make_rand_name()
	value := std_ffi.OsString.from(owned_environment_fixture('VALUE'))
	fixture_set_environment(&name, &value)!
	defer { fixture_remove_environment(&name) or { panic(err) } }
	expected := 'VALUE'
	assert_environment_value(&name, &expected)
}

fn test_remove_var() {
	name := make_rand_name()
	value := std_ffi.OsString.from(owned_environment_fixture('VALUE'))
	fixture_set_environment(&name, &value)!
	fixture_remove_environment(&name)!
	assert var_os_native(&name) == none
}

fn test_set_var_overwrite() {
	name := make_rand_name()
	first := std_ffi.OsString.from(owned_environment_fixture('1'))
	second := std_ffi.OsString.from(owned_environment_fixture('2'))
	empty := std_ffi.OsString.from(owned_environment_fixture(''))
	fixture_set_environment(&name, &first)!
	defer { fixture_remove_environment(&name) or { panic(err) } }
	fixture_set_environment(&name, &second)!
	assert_environment_value(&name, &second.bytes)
	fixture_set_environment(&name, &empty)!
	assert_environment_value(&name, &empty.bytes)
}

fn test_var_big() {
	mut value := ''
	mut index := 0
	for index < 100 {
		value += 'aaaaaaaaaa'
		index++
	}
	name := make_rand_name()
	native := std_ffi.OsString.from(value)
	fixture_set_environment(&name, &native)!
	defer { fixture_remove_environment(&name) or { panic(err) } }
	assert_environment_value(&name, &native.bytes)
}

fn test_env_set_get_huge() {
	name := make_rand_name()
	value := std_ffi.OsString.from('x'.repeat(10000))
	fixture_set_environment(&name, &value)!
	assert_environment_value(&name, &value.bytes)
	fixture_remove_environment(&name)!
	assert var_os_native(&name) == none
}

fn test_env_set_var() {
	name := make_rand_name()
	mut old_snapshot := vars_os()
	value := std_ffi.OsString.from(owned_environment_fixture('VALUE'))
	fixture_set_environment(&name, &value)!
	defer { fixture_remove_environment(&name) or { panic(err) } }
	assert !snapshot_contains(mut old_snapshot, &name, &value)
	mut fresh_snapshot := vars_os()
	assert snapshot_contains(mut fresh_snapshot, &name, &value)
}

fn snapshot_contains(mut snapshot VarsOs, name &std_ffi.OsString, value &std_ffi.OsString) bool {
	for {
		entry := snapshot.next() or { return false }
		if entry.name.equals(name) && entry.value.equals(value) { return true }
	}
	return false
}

fn test_non_unicode_native_names_and_values_remain_lossless() {
	mut name_bytes := owned_environment_fixture('CODEX_ENV_NATIVE_')
	mut value_bytes := owned_environment_fixture('value_')
	$if windows {
		name_bytes += '\xed\xa0\x80'
		value_bytes += '\xed\xb0\x80'
	} $else {
		name_bytes += '\xff'
		value_bytes += '\xfe'
	}
	name := std_ffi.OsString.from(name_bytes)
	value := std_ffi.OsString.from(value_bytes)
	assert var_os_native(&name) == none
	fixture_set_environment(&name, &value)!
	defer { fixture_remove_environment(&name) or { panic(err) } }
	for _ in 0 .. 2 {
		actual := var_os_native(&name) or { panic('native value disappeared') }
		assert actual.equals(&value)
		assert !actual.to_str().present
		mut snapshot := vars_os()
		assert snapshot_contains(mut snapshot, &name, &value)
	}
	// Debug on Vars reads native entries without running next's Unicode unwrap.
	unicode_snapshot := vars()
	assert unicode_snapshot.debug().contains(name.debug())
	assert !name.to_str().present
	assert !value.to_str().present
}
