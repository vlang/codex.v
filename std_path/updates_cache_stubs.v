module std_path

// STUB: Path::join's owned PathBuf boundary for updates_cache's relative filename.
// This legacy signature returns owned native bytes instead of a PathBuf wrapper.
pub fn (path &Path) join(component &string) string {
	child := Path.new(component)
	joined := path.join_path(&child)
	return joined.bytes
}
