module std_env

import std_ffi
import std_iter

// Selected std/src/env.rs operations at Rust 1.95.0,
// 59807616e1fa2540724bfbac14d7976d7e4a3860. No claim is made for unrelated
// argument, directory, PATH-list, or environment-mutator APIs.

// Named representations of Rust's owned (String, String)/(OsString, OsString).
pub struct Var {
pub:
	name  string
	value string
}

pub struct OsVar {
pub:
	name  std_ffi.OsString
	value std_ffi.OsString
}

// An iterator over a snapshot of the environment variables of this process.
// This structure is created by vars().
pub struct Vars {
mut:
	inner VarsOs
}

// An iterator over a snapshot of the environment variables of this process.
// This structure is created by vars_os(). Unix owns the source Vec::IntoIter;
// Windows retains the raw wide block and parses entries only as they are read.
pub struct VarsOs {
mut:
	entries std_iter.ArrayIntoIter[OsVar]
	wide    []u16
	cursor  WideEnvironmentCursor
}

struct WideEnvironmentCursor {
mut:
	position int
}

// Returns an iterator of (variable, value) pairs of strings, for all the
// environment variables of the current process.
//
// The returned iterator contains a snapshot of the process's environment
// variables at the time of this invocation. Modifications to environment
// variables afterwards will not be reflected in the returned iterator.
//
// While iterating, the returned iterator will panic if any key or value in the
// environment is not valid Unicode. If this is not desired, use vars_os().
pub fn vars() Vars {
	return Vars{ inner: vars_os() }
}

// Returns an iterator of (variable, value) pairs of OS strings, for all the
// environment variables of the current process.
//
// The returned iterator contains a snapshot of the process's environment
// variables at the time of this invocation. Modifications to environment
// variables afterwards will not be reflected in the returned iterator.
//
// The returned iterator does not check Unicode validity. To panic on invalid
// UTF-8 while iterating, use vars() instead.
pub fn vars_os() VarsOs {
	return native_vars_os()
}

// Rust's blanket IntoIterator for Iterator consumes and returns the iterator.
pub fn (vars Vars) into_iter() Vars {
	return vars
}

pub fn (vars VarsOs) into_iter() VarsOs {
	return vars
}

pub fn (mut vars Vars) next() ?Var {
	entry := vars.inner.next() or { return none }
	name := entry.name.into_string() or {
		panic('called `Result::unwrap()` on an `Err` value: ${err.msg()}')
	}
	value := entry.value.into_string() or {
		panic('called `Result::unwrap()` on an `Err` value: ${err.msg()}')
	}
	return Var{ name: name, value: value }
}

pub fn (mut vars VarsOs) next() ?OsVar {
	$if windows {
		return next_wide_environment(&vars.wide, mut vars.cursor)
	} $else {
		return vars.entries.next()
	}
}

pub fn (vars &Vars) size_hint() (usize, ?usize) {
	return vars.inner.size_hint()
}

pub fn (vars &VarsOs) size_hint() (usize, ?usize) {
	$if windows {
		// sys/env/windows.rs::Env has Iterator's default size_hint.
		return usize(0), ?usize(none)
	} $else {
		remaining := usize(vars.entries.as_slice().len)
		return remaining, ?usize(remaining)
	}
}

// sys/env/windows.rs::EnvIterator::next. This is executable on every platform
// to verify the source's malformed-line and leading-equals rules locally.
fn next_wide_environment(wide &[]u16, mut cursor WideEnvironmentCursor) ?OsVar {
	for cursor.position < wide.len && (*wide)[cursor.position] != 0 {
		start := cursor.position
		for cursor.position < wide.len && (*wide)[cursor.position] != 0 { cursor.position++ }
		end := cursor.position
		cursor.position++
		// Windows allows names beginning with '='. Any later '=' separates
		// the name and value. The entry is nonempty because zero ends the block.
		mut separator := start + 1
		for separator < end && (*wide)[separator] != u16(`=`) { separator++ }
		if separator == end { continue }
		return OsVar{
			name:  std_ffi.OsString.from_wide_range(wide, start, separator)
			value: std_ffi.OsString.from_wide_range(wide, separator + 1, end)
		}
	}
	return none
}
