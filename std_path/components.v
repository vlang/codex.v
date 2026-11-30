module std_path

// Selected source: Rust 1.95 library/std/src/path.rs::Components and its
// PartialEq dependency chain, 59807616e1fa2540724bfbac14d7976d7e4a3860.
// Native OsStr slices are represented as offsets into a borrowed byte owner.

// A single component of a path, corresponding to a substring between path
// separators. Prefix occurs only in Windows paths; the other variants are the
// root directory, current directory, parent directory, and normal components.
enum PathComponentKind {
	prefix
	root
	cur_dir
	parent_dir
	normal
}

struct PathComponent {
	kind   PathComponentKind
	start  int
	end    int
	prefix WindowsPrefix
}

// Component parsing works by a double-ended state machine; the front and back
// cursors track the parts consumed. Going forward, a path has a prefix, a
// starting directory component, and a body of normal components.
enum ComponentState {
	prefix    // c:
	start_dir // / or . or nothing
	body      // foo/bar/baz
	done
}

struct PathComponents {
	source &string
	prefix WindowsPrefix
	// True only for a physical root separator. Most Windows prefixes can
	// additionally have a logical root, e.g. \\server\share == \\server\share\.
	has_physical_root bool
	// V makes Rust's sys::path::HAS_PREFIXES constant explicit so the original
	// Windows source fixtures can also execute on a Unix host. Public methods
	// always use the native platform; there is no caller-selected path policy.
	has_prefixes bool
mut:
	start int
	end   int
	front ComponentState
	back  ComponentState
}

fn native_has_prefixes() bool {
	$if windows {
		return true
	} $else {
		return false
	}
}

// Repeated separators and nonleading '.' are normalized away. A leading '.'
// is retained, and trailing separators are ignored. No other normalization
// takes place: a/c and a/b/../c remain distinct because b might be a symlink.
fn new_components(path &Path, has_prefixes bool) PathComponents {
	prefix := if has_prefixes { parse_windows_prefix(path) } else { WindowsPrefix{} }
	after_prefix := path.start + prefix.length
	physical_root := after_prefix < path.end && component_is_separator((*path.source)[after_prefix], has_prefixes, false)
	return PathComponents{
		source:            path.source
		prefix:            prefix
		has_physical_root: physical_root
		has_prefixes:      has_prefixes
		start:             path.start
		end:               path.end
		// A platform-specific initial state avoids a turn of the state
		// machine on platforms which do not have a Prefix.
		front:             if has_prefixes { .prefix } else { .start_dir }
		back:              .body
	}
}

// How long is the prefix, if any?
fn (iter &PathComponents) prefix_len() int {
	return if iter.has_prefixes { iter.prefix.length } else { 0 }
}

fn (iter &PathComponents) prefix_verbatim() bool {
	return iter.has_prefixes && iter.prefix.kind in [.verbatim, .verbatim_unc, .verbatim_disk]
}

// How much of the prefix is left from the point of view of iteration?
fn (iter &PathComponents) prefix_remaining() int {
	return if iter.has_prefixes && iter.front == .prefix { iter.prefix_len() } else { 0 }
}

// Given the iteration so far, how much of the pre-Body path is left?
fn (iter &PathComponents) len_before_body() int {
	root := if int(iter.front) <= int(ComponentState.start_dir) && iter.has_physical_root {
		1
	} else {
		0
	}
	cur_dir := if int(iter.front) <= int(ComponentState.start_dir) && iter.include_cur_dir() {
		1
	} else {
		0
	}
	return iter.prefix_remaining() + root + cur_dir
}

// Is iteration complete?
fn (iter &PathComponents) finished() bool {
	return iter.front == .done || iter.back == .done || int(iter.front) > int(iter.back)
}

fn component_is_separator(character u8, has_prefixes bool, verbatim bool) bool {
	if has_prefixes { return character == `\\` || (character == `/` && !verbatim) }
	return character == `/`
}

fn path_is_separator(character u8, verbatim bool) bool {
	return component_is_separator(character, native_has_prefixes(), verbatim)
}

fn (iter &PathComponents) is_sep_byte(character u8) bool {
	return component_is_separator(character, iter.has_prefixes, iter.prefix_verbatim())
}

// Is the original path rooted?
fn (iter &PathComponents) has_root() bool {
	return iter.has_physical_root || (iter.has_prefixes && iter.prefix.kind != .none && iter.prefix.kind != .disk)
}

// Should the normalized path include a leading '.'?
fn (iter &PathComponents) include_cur_dir() bool {
	if iter.has_root() { return false }
	start := iter.start + iter.prefix_remaining()
	length := iter.end - start
	if length == 1 { return (*iter.source)[start] == `.` }
	return length >= 2 && (*iter.source)[start] == `.` && iter.is_sep_byte((*iter.source)[start + 1])
}

// Parse a byte sequence following the OsStr encoding into its component.
// ASCII-bounded ranges remain valid OsStr slices, including Windows WTF-8.
fn (iter &PathComponents) parse_single_component(start int, end int) ?PathComponent {
	length := end - start
	if length == 0 { return none }
	if length == 1 && (*iter.source)[start] == `.` {
		if iter.has_prefixes && iter.prefix_verbatim() {
			return PathComponent{ kind: .cur_dir, start: start, end: end }
		}
		// '.' components are normalized away except at the beginning of a
		// path, which is treated separately by include_cur_dir.
		return none
	}
	if length == 2 && (*iter.source)[start] == `.` && (*iter.source)[start + 1] == `.` {
		return PathComponent{ kind: .parent_dir, start: start, end: end }
	}
	return PathComponent{ kind: .normal, start: start, end: end }
}

struct ParsedPathComponent {
	size      int
	component ?PathComponent
}

// Parse from the left, returning the number of bytes consumed.
fn (iter &PathComponents) parse_next_component() ParsedPathComponent {
	mut end := iter.start
	for end < iter.end && !iter.is_sep_byte((*iter.source)[end]) { end++ }
	extra := if end < iter.end { 1 } else { 0 }
	// The component is a valid substring because it was split on a separator.
	return ParsedPathComponent{ size: end - iter.start + extra, component: iter.parse_single_component(iter.start, end) }
}

// Parse from the right, returning the number of bytes consumed.
fn (iter &PathComponents) parse_next_component_back() ParsedPathComponent {
	body_start := iter.start + iter.len_before_body()
	mut start := iter.end
	for start > body_start && !iter.is_sep_byte((*iter.source)[start - 1]) { start-- }
	extra := if start > body_start { 1 } else { 0 }
	// The component is a valid substring because it was split on a separator.
	return ParsedPathComponent{ size: iter.end - start + extra, component: iter.parse_single_component(start, iter.end) }
}

fn (mut iter PathComponents) next() ?PathComponent {
	for !iter.finished() {
		match iter.front {
			// Most likely case first.
			.body {
				if iter.start < iter.end {
					parsed := iter.parse_next_component()
					iter.start += parsed.size
					if component := parsed.component { return component }
				} else {
					iter.front = .done
				}
			}
			.start_dir {
				iter.front = .body
				if iter.has_physical_root {
					start := iter.start
					iter.start++
					return PathComponent{ kind: .root, start: start, end: start + 1 }
				} else if iter.has_prefixes && iter.prefix.kind != .none {
					if iter.prefix.kind != .disk && !iter.prefix_verbatim() {
						return PathComponent{ kind: .root, start: iter.start, end: iter.start }
					}
				} else if iter.include_cur_dir() {
					start := iter.start
					iter.start++
					return PathComponent{ kind: .cur_dir, start: start, end: start + 1 }
				}
			}
			.prefix {
				iter.front = .start_dir
				if iter.prefix_len() > 0 {
					start := iter.start
					iter.start += iter.prefix_len()
					return PathComponent{ kind: .prefix, start: start, end: iter.start, prefix: iter.prefix }
				}
			}
			.done { panic('finished component iterator') }
		}
	}
	return none
}

fn (mut iter PathComponents) next_back() ?PathComponent {
	for !iter.finished() {
		match iter.back {
			.body {
				if iter.end - iter.start > iter.len_before_body() {
					parsed := iter.parse_next_component_back()
					iter.end -= parsed.size
					if component := parsed.component { return component }
				} else {
					iter.back = .start_dir
				}
			}
			.start_dir {
				iter.back = if iter.has_prefixes { .prefix } else { .done }
				if iter.has_physical_root {
					iter.end--
					return PathComponent{ kind: .root, start: iter.end, end: iter.end + 1 }
				} else if iter.has_prefixes && iter.prefix.kind != .none {
					if iter.prefix.kind != .disk && !iter.prefix_verbatim() {
						return PathComponent{ kind: .root, start: iter.end, end: iter.end }
					}
				} else if iter.include_cur_dir() {
					iter.end--
					return PathComponent{ kind: .cur_dir, start: iter.end, end: iter.end + 1 }
				}
			}
			.prefix {
				iter.back = .done
				if iter.prefix_len() > 0 {
					return PathComponent{ kind: .prefix, start: iter.start, end: iter.end, prefix: iter.prefix }
				}
				return none
			}
			.done { panic('finished component iterator') }
		}
	}
	return none
}

// Byte-slice PartialEq without constructing an owned V string slice. The
// source compares the same readable range after checking equal lengths.
fn path_bytes_equal(left &string, left_start int, left_end int, right &string, right_start int, right_end int) bool {
	if left_end - left_start != right_end - right_start { return false }
	for offset in 0 .. left_end - left_start {
		if (*left)[left_start + offset] != (*right)[right_start + offset] { return false }
	}
	return true
}

fn path_component_equal(left_path &Path, left &PathComponent, right_path &Path, right &PathComponent) bool {
	if left.kind != right.kind { return false }
	return match left.kind {
		.prefix { windows_prefix_equal(left_path, &left.prefix, right_path, &right.prefix) }
		.root, .cur_dir, .parent_dir { true }
		.normal {
			path_bytes_equal(left_path.source, left.start, left.end, right_path.source, right.start, right.end)
		}
	}
}

fn (iter &PathComponents) equals(other &PathComponents) bool {
	// Fast path for exact matches, e.g. hashmap lookups. Prefix/root fields are
	// covered by the path buffer or matter only to prefix_verbatim.
	if iter.end - iter.start == other.end - other.start && iter.front == other.front
		&& iter.back == .body && other.back == .body && iter.prefix_verbatim() == other.prefix_verbatim() {
		// Possible future improvement: a reverse memcmp/bcmp could bail out
		// earlier when comparing back to front.
		if path_bytes_equal(iter.source, iter.start, iter.end, other.source, other.start, other.end) {
			return true
		}
	}
	// Compare back to front since absolute paths often share long prefixes.
	mut left := *iter
	mut right := *other
	left_path := Path.new(iter.source)
	right_path := Path.new(other.source)
	for {
		left_component := left.next_back()
		right_component := right.next_back()
		if l := left_component {
			if r := right_component {
				if !path_component_equal(&left_path, &l, &right_path, &r) { return false }
			} else {
				return false
			}
		} else {
			return right_component == none
		}
	}
	return true
}

pub fn (path &Path) equals(other &Path) bool {
	left := new_components(path, native_has_prefixes())
	right := new_components(other, native_has_prefixes())
	return left.equals(&right)
}

// Existing V callers collect Components before indexing. Preserve that adapter
// while the source iterator owns all parsing and normalization decisions.
fn path_components(path &Path) []PathComponent {
	mut iter := new_components(path, native_has_prefixes())
	mut components := []PathComponent{}
	for {
		component := iter.next() or { break }
		components << component
	}
	return components
}
