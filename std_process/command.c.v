module std_process

import std_env
import std_ffi
import std_io
import std_path

#flag windows -lntdll
#include "@VMODROOT/std_process/native.h"

// Rust 1.95 at 59807616e1fa2540724bfbac14d7976d7e4a3860:
// std/process.rs's selected Command methods, sys/process/env.rs's mutations
// and iterator, and sys/process/{mod.rs,unix,windows.rs}'s output path.
// Native syscall and pipe ownership is kept in the adjacent platform headers.
// MIT license: ../std_iter/LICENSE-RUST-MIT.
fn C.codex_process_output(executable &char, executable_len usize, argv &&char, argv_lens &usize, envp &&char, envp_lens &usize, envp_key_lens &usize, path_changed int, stdin_mode int, stdout_mode int, stderr_mode int, out_bytes &&u8, out_len &usize, err_bytes &&u8, err_len &usize, status &i32, capture_failed &i32, error_tag &i32) i32
fn C.codex_process_windows_env_compare(left &char, left_len usize, right &char, right_len usize, ordering &i32) i32
fn C.codex_process_exit_code(status i32, value &i32) int

// Stdio's named constructors become Copy configuration values. File-handle
// conversions are not part of the selected Command::output dependency surface.
pub enum Stdio {
	inherit
	null
	piped
}

// Native wait status: Unix retains all signal/status bits; Windows retains the
// complete DWORD exit code. Both sources define success as a zero native value.
pub struct ExitStatus {
	status i32
}

pub fn (status ExitStatus) success() bool {
	return status.status == 0
}

pub fn (status ExitStatus) code() ?i32 {
	mut value := i32(0)
	if C.codex_process_exit_code(status.status, &value) == 0 { return none }
	return value
}

// Captured byte vectors use owned byte-preserving V strings. No UTF-8 decoding
// is performed; callers must explicitly choose lossy or strict conversion.
pub struct Output {
pub:
	status ExitStatus
	stdout string
	stderr string
}

// A sorted owned array represents CommandEnv's BTreeMap. Equal-key insertion
// replaces only the value, preserving the original key spelling as BTreeMap
// does (observable on Windows's case-insensitive environment keys).
struct EnvChange {
	name std_ffi.OsString
mut:
	value   std_ffi.OsString
	present bool
}

pub struct Command {
mut:
	executable        string
	arguments         []string
	environment       []EnvChange
	clear_environment bool
	saw_path          bool
	saw_nul           bool
	stdin_mode        Stdio
	stdout_mode       Stdio
	stderr_mode       Stdio
	stdin_set         bool
	stdout_set        bool
	stderr_set        bool
}

// AsRef<OsStr> for a borrowed PathBuf: Command owns a copy of the native bytes.
pub fn Command.new(executable &std_path.PathBuf) Command {
	view := executable.as_path()
	bytes := view.to_path_buf()
	saw_nul := bytes.contains('\x00')
	return Command{ executable: bytes, saw_nul: saw_nul }
}

// Rust copies even when the generic AsRef argument is itself an owned PathBuf.
pub fn Command.new_owned(executable std_path.PathBuf) Command {
	command := Command.new(&executable)
	drop_owned(executable)
	return command
}

pub fn Command.new_os(executable &std_ffi.OsString) Command {
	return Command{ executable: executable.bytes.clone(), saw_nul: executable.bytes.contains('\x00') }
}

// Arguments are passed literally, without shell splitting or expansion.
pub fn (mut command Command) arg(argument &string) {
	command.saw_nul = command.saw_nul || argument.contains('\x00')
	command.arguments << argument.clone()
}

pub fn (mut command Command) arg_os(argument &std_ffi.OsString) {
	command.arg(&argument.bytes)
}

// IntoIterator consumes the supplied list. Each AsRef item is copied by arg,
// matching Rust's allocation boundary instead of moving borrowed item storage.
pub fn (mut command Command) args(arguments []string) {
	for index in 0 .. arguments.len { command.arg(&arguments[index]) }
	drop_owned(arguments)
}

// Insert or update an explicit environment mapping. Unmentioned variables
// continue to inherit unless env_clear has been called.
pub fn (mut command Command) env(name &string, value &string) {
	command.maybe_saw_path(name)
	env_insert_owned(mut command.environment, std_ffi.OsString.from(name.clone()),
		std_ffi.OsString.from(value.clone()), true)
}

pub fn (mut command Command) env_os(name &std_ffi.OsString, value &std_ffi.OsString) {
	command.maybe_saw_path(&name.bytes)
	env_insert_owned(mut command.environment, name.clone(), value.clone(), true)
}

// Removal suppresses both a previous explicit value and future inheritance.
// After env_clear, no tombstone is needed because nothing can be inherited.
pub fn (mut command Command) env_remove(name &string) {
	command.maybe_saw_path(name)
	if command.clear_environment {
		env_remove(mut command.environment, name)
	} else {
		env_insert_owned(mut command.environment, std_ffi.OsString.from(name.clone()), std_ffi.OsString{}, false)
	}
}

pub fn (mut command Command) env_remove_os(name &std_ffi.OsString) {
	command.env_remove(&name.bytes)
}

// Clears explicit changes and prevents inheriting the parent environment.
pub fn (mut command Command) env_clear() {
	command.clear_environment = true
	// BTreeMap::clear drops its old tree. Replacing the owned V array also
	// destroys its elements; array.clear alone only changes the live length.
	command.environment = []EnvChange{}
}

fn (mut command Command) maybe_saw_path(name &string) {
	path := 'PATH'
	if !command.saw_path && environment_key_compare(name, &path) == 0 {
		command.saw_path = true
	}
}

// Borrowed Option<&OsStr>. The owner must outlive this Copy descriptor.
pub struct BorrowedOsStringOption {
pub:
	present bool
	value   &std_ffi.OsString = unsafe { nil }
}

pub struct CommandEnv {
pub:
	name  &std_ffi.OsString
	value BorrowedOsStringOption
}

pub struct CommandEnvs {
	command &Command
mut:
	position int
}

// Only explicit changes are exposed, in EnvKey order; inherited variables are
// not included. A removed mapping yields None for its value.
pub fn (command &Command) get_envs() CommandEnvs {
	return CommandEnvs{ command: command }
}

pub fn (mut iter CommandEnvs) next() ?CommandEnv {
	if iter.position == iter.command.environment.len { return none }
	index := iter.position
	iter.position++
	entry := &iter.command.environment[index]
	return CommandEnv{
		name:  &entry.name
		value: BorrowedOsStringOption{ present: entry.present, value: &entry.value }
	}
}

pub fn (iter &CommandEnvs) len() int {
	return iter.command.environment.len - iter.position
}

pub fn (iter &CommandEnvs) is_empty() bool {
	return iter.len() == 0
}

pub fn (iter &CommandEnvs) size_hint() (int, ?int) {
	length := iter.len()
	return length, ?int(length)
}

pub fn (mut command Command) stdin(mode Stdio) {
	command.stdin_mode = mode
	command.stdin_set = true
}

pub fn (mut command Command) stdout(mode Stdio) {
	command.stdout_mode = mode
	command.stdout_set = true
}

pub fn (mut command Command) stderr(mode Stdio) {
	command.stderr_mode = mode
	command.stderr_set = true
}

// Capture at spawn time, applying explicit changes to the then-current parent
// environment. This preserves raw Unix bytes and Windows WTF-8 names/values.
fn (command &Command) capture_env() []EnvChange {
	mut result := []EnvChange{}
	if !command.clear_environment {
		mut inherited := std_env.vars_os()
		for {
			entry := inherited.next() or { break }
			env_insert_owned(mut result, entry.name, entry.value, true)
		}
		drop_owned(inherited)
	}
	for index in 0 .. command.environment.len {
		entry := &command.environment[index]
		if entry.present {
			env_insert_owned(mut result, entry.name.clone(), entry.value.clone(), true)
		} else {
			env_remove(mut result, &entry.name.bytes)
		}
	}
	return result
}

// Runs the command and waits, capturing output. By default stdin is closed and
// both output directions are piped. Explicit configurations override defaults.
pub fn (mut command Command) output() !Output {
	mut entries := []string{}
	mut envp_key_lens := []usize{}
	defer {
		// The pinned V checker does not synthesize all lexical-scope drops.
		// These owned temporaries end at Rust's output/capture scope boundary.
		drop_owned(entries)
		drop_owned(envp_key_lens)
	}
	changed := command.clear_environment || command.environment.len != 0
	if changed {
		captured := command.capture_env()
		for index in 0 .. captured.len {
			entry := &captured[index]
			entries << '${entry.name.bytes}=${entry.value.bytes}'
			envp_key_lens << usize(entry.name.bytes.len)
		}
		drop_owned(captured)
	}
	$if !windows {
		// Unix capture_env constructs CStrings before checking the sticky nul
		// flag. '=' in a name is not rejected by the pinned Rust constructor.
		for index in 0 .. entries.len {
			command.saw_nul = command.saw_nul || entries[index].contains('\x00')
		}
		if command.saw_nul {
			return std_io.Error.from_static_message(.invalid_input, 'nul byte found in provided data')
		}
	}
	mut argv := []&char{cap: command.arguments.len + 2}
	mut argv_lens := []usize{cap: command.arguments.len + 1}
	defer {
		drop_owned(argv)
		drop_owned(argv_lens)
	}
	argv << command.executable.str
	argv_lens << usize(command.executable.len)
	for index in 0 .. command.arguments.len {
		argv << command.arguments[index].str
		argv_lens << usize(command.arguments[index].len)
	}
	argv << &char(unsafe { nil })
	mut envp := []&char{cap: entries.len + 1}
	mut envp_lens := []usize{cap: entries.len}
	defer {
		drop_owned(envp)
		drop_owned(envp_lens)
	}
	for index in 0 .. entries.len {
		envp << entries[index].str
		envp_lens << usize(entries[index].len)
	}
	envp << &char(unsafe { nil })
	mut out_bytes := &u8(unsafe { nil })
	mut err_bytes := &u8(unsafe { nil })
	mut out_len := usize(0)
	mut err_len := usize(0)
	mut status := i32(0)
	mut capture_failed := i32(0)
	mut error_tag := i32(0)
	stdin_mode := if command.stdin_set { command.stdin_mode } else { Stdio.null }
	stdout_mode := if command.stdout_set { command.stdout_mode } else { Stdio.piped }
	stderr_mode := if command.stderr_set { command.stderr_mode } else { Stdio.piped }
	code := C.codex_process_output(command.executable.str, usize(command.executable.len),
		argv.data, argv_lens.data, if changed { envp.data } else { unsafe { nil } },
		envp_lens.data, envp_key_lens.data, int(command.saw_path || command.clear_environment), int(stdin_mode),
		int(stdout_mode), int(stderr_mode), &out_bytes, &out_len, &err_bytes, &err_len,
		&status, &capture_failed, &error_tag)
	defer {
		unsafe {
			C.free(out_bytes)
			C.free(err_bytes)
		}
	}
	if code != 0 || error_tag != 0 {
		failure := process_error(code, int(error_tag))
		// sys/process/mod.rs calls unwrap on read_to_end/read_output errors.
		if capture_failed != 0 {
			panic('called `Result::unwrap()` on an `Err` value: ${failure.debug()}')
		}
		return failure
	}
	if out_len >= usize(max_int) || err_len >= usize(max_int) {
		// Check the target's actual signed string-length range before crossing
		// the FFI boundary, leaving room for the owned string's NUL terminator.
		panic('capacity overflow')
	}
	// The C buffers cross the FFI allocation boundary once; Output owns copies
	// and the native allocations are released immediately, also without GC.
	stdout := if out_len == 0 {
		''
	} else {
		unsafe { out_bytes.vstring_with_len(int(out_len)).clone() }
	}
	stderr := if err_len == 0 {
		''
	} else {
		unsafe { err_bytes.vstring_with_len(int(err_len)).clone() }
	}
	return Output{ status: ExitStatus{ status: status }, stdout: stdout, stderr: stderr }
}

fn process_error(code i32, error_tag int) std_io.Error {
	if error_tag == 7 { return std_io.Error.from_kind(.out_of_memory) }
	$if windows {
		match error_tag {
			1 {
				return std_io.Error.from_static_message(.invalid_input, 'program path has no file name')
			}
			2 { return std_io.Error.from_static_message(.not_found, 'program not found') }
			3 {
				return std_io.Error.from_static_message(.invalid_input, 'batch file arguments are invalid')
			}
			4 {
				return std_io.Error.from_static_message(.invalid_input, 'Windows file names may not contain `"` or end with `\\`')
			}
			5 {
				return std_io.Error.from_static_message(.invalid_input, 'nul byte found in provided data')
			}
			6 {
				return std_io.Error.from_static_message(.invalid_input, 'strings passed to WinAPI cannot contain NULs')
			}
			else {}
		}
	}
	return std_io.Error.from_raw_os_error(int(code))
}

fn environment_key_compare(left &string, right &string) int {
	$if windows {
		// Native C int outputs are 32-bit, independent of V's platform-sized int.
		mut order := i32(0)
		code := C.codex_process_windows_env_compare(left.str, usize(left.len), right.str, usize(right.len), &order)
		if code != 0 {
			failure := std_io.Error.from_raw_os_error(int(code))
			panic('comparing environment keys failed: ${failure.msg()}')
		}
		return int(order)
	} $else {
		return left.compare(*right)
	}
}

fn env_position(entries &[]EnvChange, name &string) (int, bool) {
	mut low := 0
	mut high := entries.len
	for low < high {
		middle := low + (high - low) / 2
		ordering := environment_key_compare(&entries[middle].name.bytes, name)
		if ordering < 0 { low = middle + 1 } else { high = middle }
	}
	return low, low < entries.len && environment_key_compare(&entries[low].name.bytes, name) == 0
}

fn env_insert_owned(mut entries []EnvChange, name std_ffi.OsString, value std_ffi.OsString, present bool) {
	index, found := env_position(&entries, &name.bytes)
	if found {
		entries[index].value = value
		entries[index].present = present
		// BTreeMap preserves its existing key and drops the rejected new key.
		drop_owned(name)
	} else {
		entry := EnvChange{ name: name, value: value, present: present }
		entries.insert(index, entry)
	}
}

fn env_remove(mut entries []EnvChange, name &string) {
	index, found := env_position(&entries, name)
	if found {
		entries.delete(index)
	}
}
