module std_process

import encoding.utf16

// Original assertions from Rust 1.95.0 std/sys/process/windows/tests.rs,
// pinned at 59807616e1fa2540724bfbac14d7976d7e4a3860.
struct WindowsCommandCase {
	program      string
	arguments    []string
	force_quotes bool
	expected     string
}

fn test_windows_source_make_command_line() {
	cases := [
		WindowsCommandCase{
			program:      'prog'
			arguments:    ['aaa', 'bbb', 'ccc']
			force_quotes: false
			expected:     '"prog" aaa bbb ccc'
		},
		WindowsCommandCase{
			program:      'prog'
			arguments:    ['C:\\']
			force_quotes: false
			expected:     '"prog" C:\\'
		},
		WindowsCommandCase{
			program:      'prog'
			arguments:    ['2slashes\\\\']
			force_quotes: false
			expected:     '"prog" 2slashes\\\\'
		},
		WindowsCommandCase{
			program:      'prog'
			arguments:    [' C:\\']
			force_quotes: false
			expected:     '"prog" " C:\\\\"'
		},
		WindowsCommandCase{
			program:      'prog'
			arguments:    [' 2slashes\\\\']
			force_quotes: false
			expected:     '"prog" " 2slashes\\\\\\\\"'
		},
		WindowsCommandCase{
			program:      'C:\\Program Files\\blah\\blah.exe'
			arguments:    ['aaa']
			force_quotes: false
			expected:     '"C:\\Program Files\\blah\\blah.exe" aaa'
		},
		WindowsCommandCase{
			program:      'C:\\Program Files\\blah\\blah.exe'
			arguments:    ['aaa', 'v*']
			force_quotes: false
			expected:     '"C:\\Program Files\\blah\\blah.exe" aaa v*'
		},
		WindowsCommandCase{
			program:      'C:\\Program Files\\blah\\blah.exe'
			arguments:    ['aaa', 'v*']
			force_quotes: true
			expected:     '"C:\\Program Files\\blah\\blah.exe" "aaa" "v*"'
		},
		WindowsCommandCase{
			program:      'C:\\Program Files\\test'
			arguments:    ['aa"bb']
			force_quotes: false
			expected:     '"C:\\Program Files\\test" aa\\"bb'
		},
		WindowsCommandCase{
			program:      'echo'
			arguments:    ['a b c']
			force_quotes: false
			expected:     '"echo" "a b c"'
		},
		WindowsCommandCase{
			program:      'echo'
			arguments:    ['" \\" \\', '\\']
			force_quotes: false
			expected:     '"echo" "\\" \\\\\\" \\\\" \\'
		},
		WindowsCommandCase{
			program:      'πЯ音æ∞'
			arguments:    []string{}
			force_quotes: false
			expected:     '"πЯ音æ∞"'
		},
	]
	raw := []u8{}
	for entry in cases {
		result := windows_command_line_for_test(&entry.program, &entry.arguments, &raw, entry.force_quotes)
		assert result.error_tag == 0
		assert result.units == utf16.encode(entry.expected)
	}
}

fn test_windows_source_raw_args() {
	program := 'quoted exe'
	arguments := ['quote me', 'quote me *not*', '\t\\', 'internal \\"backslash-"quote',
		'optional-quotes']
	raw := [u8(0), 1, 1, 1, 0]
	expected := '"quoted exe" "quote me" quote me *not* \t\\ internal \\"backslash-"quote optional-quotes'
	result := windows_command_line_for_test(&program, &arguments, &raw, false)
	assert result.error_tag == 0
	assert result.units == utf16.encode(expected)
}
