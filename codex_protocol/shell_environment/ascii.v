module shell_environment

// Rust 1.95.0 core/src/str/mod.rs::eq_ignore_ascii_case delegates to the
// byte-slice implementation in core/src/slice/ascii.rs. This is its scalar
// eq_ignore_ascii_case_simple path, using indices for borrowed slice tails.
// It deliberately has no ASCII/Unicode lowercase-string allocation.
// The Rust Project Contributors' MIT license is in std_iter/LICENSE-RUST-MIT.
fn ascii_eq_ignore_case(left &string, right &string) bool {
	if left.len != right.len { return false }
	// FIXME(const-hack) in the source avoids const iter::zip by walking two
	// borrowed slice tails. The index below performs that same scalar walk.
	mut index := 0
	for index < left.len {
		// core/src/num/mod.rs: u8::eq_ignore_ascii_case compares each byte's
		// to_ascii_lowercase value; only the ASCII uppercase range is folded.
		left_byte := (*left)[index]
		right_byte := (*right)[index]
		folded_left := left_byte | (u8(left_byte >= `A` && left_byte <= `Z`) * 32)
		folded_right := right_byte | (u8(right_byte >= `A` && right_byte <= `Z`) * 32)
		if folded_left != folded_right { return false }
		index++
	}
	return true
}
