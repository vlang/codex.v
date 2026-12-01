module std_io

// Rust 1.95.0 library/std/src/io/error.rs, ErrorKind and its Display.
// Source: 59807616e1fa2540724bfbac14d7976d7e4a3860.
// Rust copyright and MIT license: ../std_iter/LICENSE-RUST-MIT.
pub enum ErrorKind {

	// An entity was not found, often a file.
	not_found
	// The operation lacked the necessary privileges to complete.
	permission_denied
	// The connection was refused by the remote server.
	connection_refused
	// The connection was reset by the remote server.
	connection_reset
	// The remote host is not reachable.
	host_unreachable
	// The network containing the remote host is not reachable.
	network_unreachable
	// The connection was aborted (terminated) by the remote server.
	connection_aborted
	// The network operation failed because it was not connected yet.
	not_connected
	// A socket address could not be bound because the address is already in
	// use elsewhere.
	addr_in_use
	// A nonexistent interface was requested or the requested address was not
	// local.
	addr_not_available
	// The system's networking is down.
	network_down
	// The operation failed because a pipe was closed.
	broken_pipe
	// An entity already exists, often a file.
	already_exists
	// The operation needs to block to complete, but the blocking operation was
	// requested to not occur.
	would_block
	// A filesystem object is, unexpectedly, not a directory.
	//
	// For example, a filesystem path was specified where one of the intermediate directory
	// components was, in fact, a plain file.
	not_a_directory
	// The filesystem object is, unexpectedly, a directory.
	//
	// A directory was specified when a non-directory was expected.
	is_a_directory
	// A non-empty directory was specified where an empty directory was expected.
	directory_not_empty
	// The filesystem or storage medium is read-only, but a write operation was attempted.
	read_only_filesystem
	// Loop in the filesystem or IO subsystem; often, too many levels of symbolic links.
	//
	// There was a loop (or excessively long chain) resolving a filesystem object
	// or file IO object.
	//
	// On Unix this is usually the result of a symbolic link loop; or, of exceeding the
	// system-specific limit on the depth of symlink traversal.
	filesystem_loop
	// Stale network file handle.
	//
	// With some network filesystems, notably NFS, an open file (or directory) can be invalidated
	// by problems with the network or server.
	stale_network_file_handle
	// A parameter was incorrect.
	invalid_input
	// Data not valid for the operation were encountered.
	//
	// Unlike [`InvalidInput`], this typically means that the operation
	// parameters were valid, however the error was caused by malformed
	// input data.
	//
	// For example, a function that reads a file into a string will error with
	// `InvalidData` if the file's contents are not valid UTF-8.
	//
	// [`InvalidInput`]: ErrorKind::InvalidInput
	invalid_data
	// The I/O operation's timeout expired, causing it to be canceled.
	timed_out
	// An error returned when an operation could not be completed because a
	// call to [`write`] returned [`Ok(0)`].
	//
	// This typically means that an operation could only succeed if it wrote a
	// particular number of bytes but only a smaller number of bytes could be
	// written.
	//
	// [`write`]: crate::io::Write::write
	// [`Ok(0)`]: Ok
	write_zero
	// The underlying storage (typically, a filesystem) is full.
	//
	// This does not include out of quota errors.
	storage_full
	// Seek on unseekable file.
	//
	// Seeking was attempted on an open file handle which is not suitable for seeking - for
	// example, on Unix, a named pipe opened with `File::open`.
	not_seekable
	// Filesystem quota or some other kind of quota was exceeded.
	quota_exceeded
	// File larger than allowed or supported.
	//
	// This might arise from a hard limit of the underlying filesystem or file access API, or from
	// an administratively imposed resource limitation.  Simple disk full, and out of quota, have
	// their own errors.
	file_too_large
	// Resource is busy.
	resource_busy
	// Executable file is busy.
	//
	// An attempt was made to write to a file which is also in use as a running program.  (Not all
	// operating systems detect this situation.)
	executable_file_busy
	// Deadlock (avoided).
	//
	// A file locking operation would result in deadlock.  This situation is typically detected, if
	// at all, on a best-effort basis.
	deadlock
	// Cross-device or cross-filesystem (hard) link or rename.
	crosses_devices
	// Too many (hard) links to the same filesystem object.
	//
	// The filesystem does not support making so many hardlinks to the same file.
	too_many_links
	// A filename was invalid.
	//
	// This error can also occur if a length limit for a name was exceeded.
	invalid_filename
	// Program argument list too long.
	//
	// When trying to run an external program, a system or process limit on the size of the
	// arguments would have been exceeded.
	argument_list_too_long
	// This operation was interrupted.
	//
	// Interrupted operations can typically be retried.
	interrupted

	// This operation is unsupported on this platform.
	//
	// This means that the operation can never succeed.
	unsupported

	// ErrorKinds which are primarily categorisations for OS error
	// codes should be added above.
	//
	// An error returned when an operation could not be completed because an
	// "end of file" was reached prematurely.
	//
	// This typically means that an operation could only succeed if it read a
	// particular number of bytes but only a smaller number of bytes could be
	// read.
	unexpected_eof

	// An operation could not be completed, because it failed
	// to allocate enough memory.
	out_of_memory

	// The operation was partially successful and needs to be checked
	// later on due to not blocking.
	in_progress

	// "Unusual" error kinds which do not correspond simply to (sets
	// of) OS error codes, should be added just above this comment.
	// `Other` and `Uncategorized` should remain at the end:
	//
	// A custom error that does not fall under any other I/O error kind.
	//
	// This can be used to construct your own [`Error`]s that do not match any
	// [`ErrorKind`].
	//
	// This [`ErrorKind`] is not used by the standard library.
	//
	// Errors from the standard library that do not fall under any of the I/O
	// error kinds cannot be `match`ed on, and will only match a wildcard (`_`) pattern.
	// New [`ErrorKind`]s might be added in the future for some of those.
	other

	// Any I/O error from the standard library that's not part of this list.
	//
	// Errors that are `Uncategorized` now may move to a different or a new
	// [`ErrorKind`] variant in the future. It is not recommended to match
	// an error against `Uncategorized`; use a wildcard match (`_`) instead.
	uncategorized
}

// Human-readable descriptions from ErrorKind::as_str / Display.
pub fn (kind ErrorKind) str() string {
	return match kind {
		.addr_in_use { 'address in use' }
		.addr_not_available { 'address not available' }
		.already_exists { 'entity already exists' }
		.argument_list_too_long { 'argument list too long' }
		.broken_pipe { 'broken pipe' }
		.connection_aborted { 'connection aborted' }
		.connection_refused { 'connection refused' }
		.connection_reset { 'connection reset' }
		.crosses_devices { 'cross-device link or rename' }
		.deadlock { 'deadlock' }
		.directory_not_empty { 'directory not empty' }
		.executable_file_busy { 'executable file busy' }
		.file_too_large { 'file too large' }
		.filesystem_loop { 'filesystem loop or indirection limit (e.g. symlink loop)' }
		.host_unreachable { 'host unreachable' }
		.in_progress { 'in progress' }
		.interrupted { 'operation interrupted' }
		.invalid_data { 'invalid data' }
		.invalid_filename { 'invalid filename' }
		.invalid_input { 'invalid input parameter' }
		.is_a_directory { 'is a directory' }
		.network_down { 'network down' }
		.network_unreachable { 'network unreachable' }
		.not_a_directory { 'not a directory' }
		.not_connected { 'not connected' }
		.not_found { 'entity not found' }
		.not_seekable { 'seek on unseekable file' }
		.other { 'other error' }
		.out_of_memory { 'out of memory' }
		.permission_denied { 'permission denied' }
		.quota_exceeded { 'quota exceeded' }
		.read_only_filesystem { 'read-only filesystem or storage medium' }
		.resource_busy { 'resource busy' }
		.stale_network_file_handle { 'stale network file handle' }
		.storage_full { 'no storage space' }
		.timed_out { 'timed out' }
		.too_many_links { 'too many links' }
		.uncategorized { 'uncategorized error' }
		.unexpected_eof { 'unexpected end of file' }
		.unsupported { 'unsupported' }
		.would_block { 'operation would block' }
		.write_zero { 'write zero' }
	}
}

// Derived Debug variant names from the same ErrorKind declaration.
fn (kind ErrorKind) debug_name() string {
	return match kind {
		.not_found { 'NotFound' }
		.permission_denied { 'PermissionDenied' }
		.connection_refused { 'ConnectionRefused' }
		.connection_reset { 'ConnectionReset' }
		.host_unreachable { 'HostUnreachable' }
		.network_unreachable { 'NetworkUnreachable' }
		.connection_aborted { 'ConnectionAborted' }
		.not_connected { 'NotConnected' }
		.addr_in_use { 'AddrInUse' }
		.addr_not_available { 'AddrNotAvailable' }
		.network_down { 'NetworkDown' }
		.broken_pipe { 'BrokenPipe' }
		.already_exists { 'AlreadyExists' }
		.would_block { 'WouldBlock' }
		.not_a_directory { 'NotADirectory' }
		.is_a_directory { 'IsADirectory' }
		.directory_not_empty { 'DirectoryNotEmpty' }
		.read_only_filesystem { 'ReadOnlyFilesystem' }
		.filesystem_loop { 'FilesystemLoop' }
		.stale_network_file_handle { 'StaleNetworkFileHandle' }
		.invalid_input { 'InvalidInput' }
		.invalid_data { 'InvalidData' }
		.timed_out { 'TimedOut' }
		.write_zero { 'WriteZero' }
		.storage_full { 'StorageFull' }
		.not_seekable { 'NotSeekable' }
		.quota_exceeded { 'QuotaExceeded' }
		.file_too_large { 'FileTooLarge' }
		.resource_busy { 'ResourceBusy' }
		.executable_file_busy { 'ExecutableFileBusy' }
		.deadlock { 'Deadlock' }
		.crosses_devices { 'CrossesDevices' }
		.too_many_links { 'TooManyLinks' }
		.invalid_filename { 'InvalidFilename' }
		.argument_list_too_long { 'ArgumentListTooLong' }
		.interrupted { 'Interrupted' }
		.unsupported { 'Unsupported' }
		.unexpected_eof { 'UnexpectedEof' }
		.out_of_memory { 'OutOfMemory' }
		.in_progress { 'InProgress' }
		.other { 'Other' }
		.uncategorized { 'Uncategorized' }
	}
}
