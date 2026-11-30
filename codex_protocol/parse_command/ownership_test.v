module parse_command

import std_path

fn heap_text(value string) string {
	$if ownership ? {
		return value.to_owned()
	}
	return value.clone()
}

struct CommandDebug {
mut:
	events []string
	fail   bool
}

struct CommandDebugStruct {
mut:
	formatter &CommandDebug
}

fn (mut formatter CommandDebug) debug_struct(name &string) CommandDebugStruct {
	formatter.events << name.clone()
	return CommandDebugStruct{ formatter: &formatter }
}

fn (mut builder CommandDebugStruct) field[T](name &string, value &T) {
	builder.formatter.events << name.clone()
	$if T is string {
		builder.formatter.events << value.clone()
	} $else $if T is std_path.PathBuf {
		builder.formatter.events << value.as_path().to_string_lossy()
	} $else $if T is BorrowedListPath {
		if text := value.owner.path { builder.formatter.events << text.clone() }
	} $else $if T is BorrowedSearchQuery {
		if text := value.owner.query { builder.formatter.events << text.clone() }
	} $else $if T is BorrowedSearchPath {
		if text := value.owner.path { builder.formatter.events << text.clone() }
	}
}

fn (mut builder CommandDebugStruct) finish() ! {
	if builder.formatter.fail { return error('caller formatter failure') }
	builder.formatter.events << 'finish'
}

fn test_derived_operations_retain_each_heap_owned_variant() ! {
	commands := [
		ParsedCommand.from_variant(Read{ cmd: heap_text('cat a'), name: heap_text('a'), path: std_path.PathBuf.from(heap_text('dir//a')) }),
		ParsedCommand.from_variant(ListFiles{ cmd: heap_text('ls'), path: heap_text('dir') }),
		ParsedCommand.from_variant(Search{ cmd: heap_text('rg x'), query: heap_text('x'), path: heap_text('.') }),
		ParsedCommand.from_variant(Unknown{ cmd: heap_text('echo') }),
	]
	traces := [
		['Read', 'cmd', 'cat a', 'name', 'a', 'path', 'dir//a', 'finish'],
		['ListFiles', 'cmd', 'ls', 'path', 'dir', 'finish'],
		['Search', 'cmd', 'rg x', 'query', 'x', 'path', '.', 'finish'],
		['Unknown', 'cmd', 'echo', 'finish'],
	]
	for index in 0 .. commands.len {
		for _ in 0 .. 2 {
			cloned := commands[index].clone()
			assert cloned == commands[index]
			text := commands[index].serialize_json()!
			for _ in 0 .. 2 {
				assert ParsedCommand.deserialize_json(&text)! == commands[index]
			}
			mut formatter := CommandDebug{}
			commands[index].debug_fmt(mut formatter)!
			assert formatter.events == traces[index]
			mut failing := CommandDebug{ fail: true }
			if _ := commands[index].debug_fmt(mut failing) {
				assert false
			} else {
				assert err.msg() == 'caller formatter failure'
			}
			assert text.contains('cmd')
		}
	}
	for left in 0 .. commands.len {
		for right in 0 .. commands.len {
			assert (commands[left] == commands[right]) == (left == right)
		}
	}
	assert commands[0].serialize_json()!.contains('dir//a')
	assert commands[1].serialize_json()!.contains('dir')
	assert commands[2].serialize_json()!.contains('rg x')
	assert commands[3].serialize_json()!.contains('echo')
}

fn test_clone_owns_independent_optional_strings_and_native_path() ! {
	original := ParsedCommand.from_variant(Search{ cmd: heap_text('rg'), query: heap_text('query'), path: heap_text('path') })
	mut changed := original.clone()
	mut variant := &changed.variant
	if mut variant is Search {
		variant.cmd = heap_text('other')
		variant.query = heap_text('other query')
		variant.path = heap_text('other path')
	}
	assert changed != original
	assert original.serialize_json()! == '{"type":"search","cmd":"rg","query":"query","path":"path"}'
	read := ParsedCommand.from_variant(Read{ cmd: heap_text('cat'), name: heap_text('n'), path: std_path.PathBuf.from(heap_text('a//./b')) })
	copy := read.clone()
	read_variant := copy.into_variant()
	if read_variant is Read {
		assert read_variant.path.as_path().to_string_lossy() == 'a//./b'
	} else {
		assert false
	}
	assert read.serialize_json()!.contains('a//./b')
}
