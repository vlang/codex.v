module codex_utils_absolute_path

struct AbsolutizeCase {
	path     string
	base     string
	expected string
}

fn assert_absolutize_case(case &AbsolutizeCase) {
	assert absolutize_from(&case.path, &case.base) == case.expected
}

fn test_absolute_path_without_dots_is_unchanged() {
	$if !windows {
		assert_absolutize_case(&AbsolutizeCase{'/path/to/123/456', '/base', '/path/to/123/456'})
	}
}

fn test_absolute_path_dots_are_removed() {
	$if !windows {
		assert_absolutize_case(&AbsolutizeCase{'/path/to/./123/../456', '/base', '/path/to/456'})
	}
}

fn test_relative_path_without_dot_uses_base() {
	$if !windows {
		assert_absolutize_case(&AbsolutizeCase{'path/to/123/456', '/base', '/base/path/to/123/456'})
	}
}

fn test_relative_path_with_current_dir_uses_base() {
	$if !windows {
		assert_absolutize_case(&AbsolutizeCase{'./path/to/123/456', '/base', '/base/path/to/123/456'})
	}
}

fn test_relative_path_with_parent_dir_uses_base_parent() {
	$if !windows {
		assert_absolutize_case(&AbsolutizeCase{'../path/to/123/456', '/base/cwd', '/base/path/to/123/456'})
	}
}

fn test_parent_dir_above_root_stays_at_root() {
	$if !windows {
		assert_absolutize_case(&AbsolutizeCase{'../../path/to/123/456', '/', '/path/to/123/456'})
	}
}

fn test_empty_path_uses_base() {
	$if !windows {
		assert_absolutize_case(&AbsolutizeCase{'', '/base/cwd', '/base/cwd'})
	}
}

fn test_windows_root_relative_path_uses_base_prefix() {
	$if windows {
		assert_absolutize_case(&AbsolutizeCase{r'\path\to\file', r'C:\base\cwd', r'C:\path\to\file'})
	}
}

fn test_windows_drive_relative_path_uses_path_prefix_and_base_tail() {
	$if windows {
		assert_absolutize_case(&AbsolutizeCase{r'D:path\to\file', r'C:\base\cwd', r'D:\base\cwd\path\to\file'})
	}
}
