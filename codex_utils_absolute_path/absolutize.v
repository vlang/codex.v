// Adapted from path-absolutize 3.1.1:
// Copyright (c) 2018 magiclen.org (Ron Li)
// Licensed under the MIT License.
//
// Keep this implementation local so explicit-base normalization can be
// infallible for AbsolutePathBuf.resolve_path_against_base and
// AbsolutePathBuf.join; only current-working-directory lookup remains
// fallible.
module codex_utils_absolute_path

import std_path

fn absolutize(path &string) !string {
	view := std_path.Path.new(path)
	if view.is_absolute() { return normalize_path(&view) }
	cwd := std_path.current_dir()!
	base := cwd.as_path().to_path_buf()
	return absolutize_from(path, &base)
}

fn absolutize_from(path &string, base &string) string {
	view := std_path.Path.new(path)
	base_view := std_path.Path.new(base)
	combined := path_with_base(&view, &base_view)
	combined_view := std_path.Path.new(&combined)
	return normalize_path(&combined_view)
}

fn normalize_path(path &std_path.Path) string {
	mut normalized := ''
	components := path.components()
	for component in components {
		match component.kind {
			.cur_dir {}
			.parent_dir {
				view := std_path.Path.new(&normalized)
				if parent := view.parent() {
					next := parent.to_path_buf()
					normalized = next
				}
			}
			.prefix, .root, .normal {
				bytes := component.as_os_string()
				part := std_path.Path.new(&bytes)
				view := std_path.Path.new(&normalized)
				joined := view.join_path(&part)
				next := joined.as_path().to_path_buf()
				normalized = next
			}
		}
	}
	if normalized.len == 0 { return '.' }
	return normalized
}

fn path_with_base(path &std_path.Path, base &std_path.Path) string {
	$if windows {
		if path.is_absolute() || path.has_root() {
			joined := base.join_path(path)
			return joined.as_path().to_path_buf()
		}
		components := path.components()
		if components.len == 0 || components[0].kind != .prefix {
			joined := base.join_path(path)
			return joined.as_path().to_path_buf()
		}
		mut combined := components[0].as_os_string()
		if components.len == 1 { return combined + '\\' }
		base_components := base.components()
		start := if base_components.len > 0 && base_components[0].kind == .prefix { 1 } else { 0 }
		for index in start .. base_components.len {
			bytes := base_components[index].as_os_string()
			part := std_path.Path.new(&bytes)
			view := std_path.Path.new(&combined)
			joined := view.join_path(&part)
			combined = joined.as_path().to_path_buf()
		}
		for index in 1 .. components.len {
			bytes := components[index].as_os_string()
			part := std_path.Path.new(&bytes)
			view := std_path.Path.new(&combined)
			joined := view.join_path(&part)
			combined = joined.as_path().to_path_buf()
		}
		return combined
	} $else {
		if path.is_absolute() { return path.to_path_buf() }
		joined := base.join_path(path)
		return joined.as_path().to_path_buf()
	}
}
