module config_types

import wildmatch

// Selected declarations from protocol/src/config_types.rs at Codex
// 8e694e955ae02ca737230a5468c55d5847074072. This file owns the shell policy,
// its Default and the Clone/PartialEq operations used by shell_environment.
// ShellEnvironmentPolicyInherit's Serde spelling is kebab-case.
pub enum ShellEnvironmentPolicyInherit {
	// "Core" environment variables for the platform. On UNIX, this would
	// include HOME, LOGNAME, PATH, SHELL, and USER, among others.
	core
	// Inherits the full environment from the parent process.
	all
	// Do not inherit any environment variables from the parent process.
	none_
}

pub fn ShellEnvironmentPolicyInherit.default() ShellEnvironmentPolicyInherit {
	return .all
}

pub fn (value ShellEnvironmentPolicyInherit) clone() ShellEnvironmentPolicyInherit {
	return value
}

pub type EnvironmentVariablePattern = wildmatch.WildMatchPattern

// Rust's alias inherits its target's associated constructors. V requires the
// nominal alias conversion explicitly; wildcard matching stays in its owner.
pub fn EnvironmentVariablePattern.new(pattern &string) EnvironmentVariablePattern {
	return EnvironmentVariablePattern(wildmatch.WildMatchPattern.new(pattern))
}

pub fn EnvironmentVariablePattern.new_case_insensitive(pattern &string) EnvironmentVariablePattern {
	return EnvironmentVariablePattern(wildmatch.WildMatchPattern.new_case_insensitive(pattern))
}

// Deriving the `env` based on this policy works as follows:
// 1. Create an initial map based on the `inherit` policy.
// 2. If `ignore_default_excludes` is false, filter the map using the default
//    exclude pattern(s), which are: `"*KEY*"`, `"*SECRET*"`, and `"*TOKEN*"`.
// 3. If `exclude` is not empty, filter the map using the provided patterns.
// 4. Insert any entries from `set` into the map.
// 5. If non-empty, filter the map using the `include_only` patterns.
pub struct ShellEnvironmentPolicy {
pub mut:
	// Starting point when building the environment.
	inherit ShellEnvironmentPolicyInherit = .all
	// True to skip the check to exclude default environment variables that
	// contain "KEY", "SECRET", or "TOKEN" in their name. Defaults to true.
	ignore_default_excludes bool = true
	// Environment variable names to exclude from the environment.
	exclude []EnvironmentVariablePattern
	// (key, value) pairs to insert in the environment.
	set map[string]string
	// Environment variable names to retain in the environment.
	include_only []EnvironmentVariablePattern
	// If true, the shell profile will be used to run the command.
	use_profile bool
}

pub fn ShellEnvironmentPolicy.default() ShellEnvironmentPolicy {
	return ShellEnvironmentPolicy{
		inherit:                 .all
		ignore_default_excludes: true
		exclude:                 []EnvironmentVariablePattern{}
		set:                     map[string]string{}
		include_only:            []EnvironmentVariablePattern{}
		use_profile:             false
	}
}

// Derived Clone copies each owned pattern, key, and value. In particular,
// ordinary V map/array descriptor copies would share their string allocations.
pub fn (policy &ShellEnvironmentPolicy) clone() ShellEnvironmentPolicy {
	mut exclude := []EnvironmentVariablePattern{cap: policy.exclude.len}
	for index in 0 .. policy.exclude.len {
		exclude << EnvironmentVariablePattern(policy.exclude[index].clone())
	}
	mut set := map[string]string{}
	for key, value in policy.set {
		set[key.clone()] = value.clone()
	}
	mut include_only := []EnvironmentVariablePattern{cap: policy.include_only.len}
	for index in 0 .. policy.include_only.len {
		include_only << EnvironmentVariablePattern(policy.include_only[index].clone())
	}
	return ShellEnvironmentPolicy{
		inherit:                 policy.inherit.clone()
		ignore_default_excludes: policy.ignore_default_excludes
		exclude:                 exclude
		set:                     set
		include_only:            include_only
		use_profile:             policy.use_profile
	}
}

pub fn (policy &ShellEnvironmentPolicy) == (other &ShellEnvironmentPolicy) bool {
	if policy.inherit != other.inherit || policy.ignore_default_excludes != other.ignore_default_excludes
		|| policy.exclude.len != other.exclude.len || policy.set.len != other.set.len
		|| policy.include_only.len != other.include_only.len || policy.use_profile != other.use_profile {
		return false
	}
	for index in 0 .. policy.exclude.len {
		if !policy.exclude[index].equals(&other.exclude[index]) { return false }
	}
	for key, value in policy.set {
		if right := other.set[key] {
			if value != right { return false }
		} else {
			return false
		}
	}
	for index in 0 .. policy.include_only.len {
		if !policy.include_only[index].equals(&other.include_only[index]) { return false }
	}
	return true
}
