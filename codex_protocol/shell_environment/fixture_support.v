module shell_environment

import std_env
import strings

// These private adapters exist only in test builds. They retain the Rust
// fixtures' UTF-8-lossy diagnostics and line iteration without adding production
// APIs for a test harness. Rust source: 1.95.0, commit
// 59807616e1fa2540724bfbac14d7976d7e4a3860; license: std_iter/LICENSE-RUST-MIT.
$if test {
	fn owned_fixture(value string) string {
		$if ownership ? {
			return value.to_owned()
		} $else {
			return value.clone()
		}
	}

	// The two platform-local Rust make_vars helpers have identical behavior.
	// V names the tuple fields; each source to_string retains its clone boundary.
	fn make_vars(pairs &[]std_env.Var) []std_env.Var {
		mut result := []std_env.Var{cap: pairs.len}
		for index in 0 .. pairs.len {
			result << std_env.Var{
				name:  pairs[index].name.clone()
				value: pairs[index].value.clone()
			}
		}
		return result
	}

	// Cow<str>: valid bytes borrow their owner; an invalid sequence creates the
	// owned replacement string. Borrowed views cannot outlive their input.
	struct TestLossyString {
		borrowed &string = unsafe { nil }
		owned    string
		is_owned bool
	}

	fn (value &TestLossyString) as_str() &string {
		if value.is_owned { return &value.owned }
		return value.borrowed
	}

	// alloc/src/string.rs::String::from_utf8_lossy. Range indices below are
	// borrowed UTF-8 chunk boundaries, so V need not allocate temporary slices.
	fn decode_test_output_lossy(input &string) TestLossyString {
		mut iter := TestUtf8Chunks{ source: input }
		chunk := iter.next() or { return TestLossyString{ borrowed: input } }
		if chunk.valid_end == chunk.end { return TestLossyString{ borrowed: input } }
		mut result := strings.new_builder(input.len)
		for index in chunk.start .. chunk.valid_end { result.write_u8((*input)[index]) }
		result.write_string('�')
		for {
			next := iter.next() or { break }
			for index in next.start .. next.valid_end { result.write_u8((*input)[index]) }
			if next.valid_end != next.end { result.write_string('�') }
		}
		return TestLossyString{ owned: result.str(), is_owned: true }
	}

	// core/src/str/lossy.rs::Utf8Chunk's borrowed valid/invalid slices are
	// represented by offsets into TestUtf8Chunks.source.
	struct TestUtf8Chunk {
		start     int
		valid_end int
		end       int
	}

	struct TestUtf8Chunks {
		source &string
	mut:
		position int
	}

	// core/src/str/lossy.rs::Utf8Chunks::next, including safe_get's zero sentinel
	// and UTF8_CHAR_WIDTH's exact byte ranges from core/src/str/validations.rs.
	fn (mut iter TestUtf8Chunks) next() ?TestUtf8Chunk {
		if iter.position == iter.source.len { return none }
		start := iter.position
		mut i := start
		mut valid_up_to := start
		for i < iter.source.len {
			// SAFETY in Rust: i is below the source length. V keeps bounds checks.
			// The source's get()/copied() alternatives were significantly slower.
			byte := (*iter.source)[i]
			i++
			if byte < 128 {
				// The common ASCII case bypasses the sizeable UTF8_CHAR_WIDTH table.
			} else {
				if byte >= 0xc2 && byte <= 0xdf {
					if lossy_safe_get(iter.source, i) & 192 != 128 { break }
					i++
				} else if byte >= 0xe0 && byte <= 0xef {
					second := lossy_safe_get(iter.source, i)
					if !((byte == 0xe0 && second >= 0xa0 && second <= 0xbf)
						|| (byte >= 0xe1 && byte <= 0xec && second >= 0x80 && second <= 0xbf)
						|| (byte == 0xed && second >= 0x80 && second <= 0x9f)
						|| (byte >= 0xee && byte <= 0xef && second >= 0x80 && second <= 0xbf)) {
						break
					}
					i++
					if lossy_safe_get(iter.source, i) & 192 != 128 { break }
					i++
				} else if byte >= 0xf0 && byte <= 0xf4 {
					second := lossy_safe_get(iter.source, i)
					if !((byte == 0xf0 && second >= 0x90 && second <= 0xbf)
						|| (byte >= 0xf1 && byte <= 0xf3 && second >= 0x80 && second <= 0xbf)
						|| (byte == 0xf4 && second >= 0x80 && second <= 0x8f)) {
						break
					}
					i++
					if lossy_safe_get(iter.source, i) & 192 != 128 { break }
					i++
					if lossy_safe_get(iter.source, i) & 192 != 128 { break }
					i++
				} else {
					break
				}
			}
			valid_up_to = i
		}
		// Source safety invariants: i <= source.len(), as each increment is
		// followed by the loop bound or safe_get's continuation-byte check;
		// valid_up_to <= i, since it is assigned only from the increasing i.
		// All bytes through valid_up_to are valid UTF-8. Keeping offsets avoids
		// Rust's unchecked splitting and from_utf8_unchecked operations in V.
		iter.position = i
		return TestUtf8Chunk{ start: start, valid_end: valid_up_to, end: i }
	}

	fn lossy_safe_get(source &string, index int) u8 {
		if index >= source.len { return 0 }
		return (*source)[index]
	}

	// core/src/str/mod.rs::lines is split_inclusive('\n').map(LinesMap).
	// LinesMap removes one newline and then a preceding carriage return; a bare
	// carriage return is retained. V's split_into_lines would also split bare CR.
	struct TestLines {
		source &string
	mut:
		position int
	}

	fn (mut lines TestLines) next() ?string {
		if lines.position == lines.source.len { return none }
		start := lines.position
		mut end := start
		for end < lines.source.len && (*lines.source)[end] != `\n` { end++ }
		if end < lines.source.len {
			lines.position = end + 1
			if end > start && (*lines.source)[end - 1] == `\r` { end-- }
		} else {
			lines.position = end
		}
		// V cannot return &str; the test owns each yielded line while retaining
		// the original source owner, rather than exporting a dangling slice.
		return (*lines.source)[start..end]
	}
}
