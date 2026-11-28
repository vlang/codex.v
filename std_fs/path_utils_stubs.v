module std_fs

import std_path
import std_io

// STUB: std::fs::FileType's symlink query, observed by utils/path-utils.
pub struct FileType {
	symlink bool
}

// STUB: std::fs::Metadata::file_type preserves the no-follow metadata result.
pub fn (metadata &Metadata) file_type() FileType {
	return FileType{ symlink: metadata.symlink }
}

// STUB: std::fs::FileType::is_symlink.
pub fn (kind FileType) is_symlink() bool {
	return kind.symlink
}

// STUB: std::fs::symlink_metadata uses the native no-follow adapter, retaining
// missing-file errors separately from inaccessible paths and other failures.
pub fn symlink_metadata(path &std_path.Path) !Metadata {
	return Metadata{ symlink: path.symlink_metadata_is_symlink()! }
}

// STUB: std::fs::create_dir_all's iterative ancestor creation (Rust 1.95).
// Empty paths and roots succeed; existing non-directories retain their errors.
pub fn create_dir_all(path &std_path.Path) ! {
	if path.to_path_buf().len == 0 || path.parent() == none {
		return
	}
	// Path is a Copy-equivalent view into the caller's borrowed path bytes.
	mut uncreated := []std_path.Path{}
	mut ancestor := *path
	for {
		if ancestor.to_path_buf().len == 0 || ancestor.parent() == none {
			break
		}
		create_directory(&ancestor) or {
			if err is std_io.Error && err.kind() == .not_found {
				uncreated << ancestor
				ancestor = ancestor.parent() or { break }
				continue
			}
			if err is std_io.Error && err.kind() == .already_exists && ancestor.is_dir() {
				break
			}
			return err
		}
		break
	}
	for index := uncreated.len - 1; index >= 0; index-- {
		directory := uncreated[index]
		create_directory(&directory) or {
			if err is std_io.Error && err.kind() == .already_exists && directory.is_dir() {
				continue
			}
			return err
		}
	}
}
