module dunce

import std_path

fn test_reserved_device_stems_and_extensions() {
	for value in ['CON', 'con', 'con.con', 'COM4', 'COM4.txt', 'COM4 .txt', 'con.', 'con .', 'con  ',
		'con . ', 'con . .txt', 'con.....txt', 'PrN.....'] {
		assert is_reserved(&value)
	}
	for value in [' PrN.....', ' CON', 'COM0', 'COM77', ' CON ', '.CON', '@CON', 'not.CON', 'CON。'] {
		assert !is_reserved(&value)
	}
}

fn test_windows_filename_validation_and_utf16_length() {
	for value in ['..', '.', 'aaaaaaaaaa:', 'ą:ą', '', 'a ', ' a. ', 'a/', '/a', '/', '\\', '\\a',
		'<x>', 'a*', '?x', 'a\x00a', '\x1f', 'a'.repeat(257)] {
		assert !is_valid_filename(&value)
	}
	for value in ['®'.repeat(254), 'ファイル', 'a', 'a.aaaaaaaa', 'a........a', '       b'] {
		assert is_valid_filename(&value)
	}
	for value in ['a', '€', '本'] {
		assert windows_char_len(&value) == 1
	}
	for value in ['🧐', '®®'] {
		assert windows_char_len(&value) == 2
	}
}

fn test_simplification_preserves_borrowed_owner_and_windows_path_meaning() {
	mut text := r'\\?\C:\foo\😀'
	$if ownership ? {
		text = r'\\?\C:\foo\😀'.to_owned()
	}
	view := std_path.Path.new(&text)
	first := simplified(&view)
	second := simplified(&view)
	assert first.equals(&second)
	$if windows {
		assert first.to_path_buf() == r'C:\foo\😀'
	} $else {
		assert first.to_path_buf() == text
	}
	assert text == r'\\?\C:\foo\😀'
	$if windows {
		for input in [r'\\?\C:\CON', r'\\?\C:\foo\.\bar', r'\\?\C:\foo\..\bar', r'\\?\serv\',
			r'\\.\C:\notdisk', r'\\?\GLOBALROOT\Device\ImDisk0\path\to\file.txt'] {
			path := std_path.Path.new(&input)
			assert simplified(&path).equals(&path)
		}
		long := r'\\?\C:\' + '®'.repeat(160) + '\\' + '®'.repeat(160)
		path := std_path.Path.new(&long)
		assert simplified(&path).equals(&path)
	}
}
