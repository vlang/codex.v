module std_io

// std/sys/io/error/windows.rs, with numeric values from the same pinned
// sys/pal/windows/c/windows_sys.rs. Both Win32 and Winsock mappings are retained.
fn windows_console_error_kind(code u32) ErrorKind {
	return match code {
		5 { .permission_denied }
		183 { .already_exists }
		80 { .already_exists }
		109 { .broken_pipe }
		2, 3, 15, 53, 67 { .not_found }
		232 { .broken_pipe }
		123, 161 { .invalid_filename }
		87 { .invalid_input }
		8, 14 { .out_of_memory }
		121, 258, 594, 995, 1053, 1121, 1460, 5910, 7012, 7040, 8014, 8226, 9705, 13805, 15402,
		15403 {
			.timed_out
		}
		120 { .unsupported }
		1232 { .host_unreachable }
		1231 { .network_unreachable }
		267 { .not_a_directory }
		336 { .is_a_directory }
		145 { .directory_not_empty }
		19 { .read_only_filesystem }
		112, 39 { .storage_full }
		132 { .not_seekable }
		1295 { .quota_exceeded }
		223 { .file_too_large }
		170 { .resource_busy }
		1131 { .deadlock }
		17 { .crosses_devices }
		1142 { .too_many_links }
		206 { .invalid_filename }
		1921 { .filesystem_loop }
		10013 { .permission_denied }
		10048 { .addr_in_use }
		10049 { .addr_not_available }
		10053 { .connection_aborted }
		10061 { .connection_refused }
		10054 { .connection_reset }
		10022 { .invalid_input }
		10057 { .not_connected }
		10035 { .would_block }
		10060 { .timed_out }
		10065 { .host_unreachable }
		10050 { .network_down }
		10051 { .network_unreachable }
		10069 { .quota_exceeded }
		else { .uncategorized }
	}
}
