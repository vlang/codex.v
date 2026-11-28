// STUB: Native std::fs boundaries used by utils/path-utils.
#ifndef CODEX_PATH_UTILS_NATIVE_H
#define CODEX_PATH_UTILS_NATIVE_H
#include <stdint.h>
#include <stdlib.h>
#include <string.h>
#include <errno.h>

#ifdef _WIN32
#include <windows.h>
#include <winioctl.h>
#include <wchar.h>

// STUB: Rust std's filesystem path conversion, at the V UTF-8 path boundary.
static wchar_t *codex_path_wide(const char *text, int32_t *code) {
    int count = MultiByteToWideChar(CP_UTF8, MB_ERR_INVALID_CHARS, text, -1, NULL, 0);
    if (!count) { *code = (int32_t)GetLastError(); return NULL; }
    wchar_t *wide = malloc((size_t)count * sizeof(wchar_t));
    if (!wide) { *code = ERROR_NOT_ENOUGH_MEMORY; return NULL; }
    if (!MultiByteToWideChar(CP_UTF8, MB_ERR_INVALID_CHARS, text, -1, wide, count)) {
        *code = (int32_t)GetLastError(); free(wide); return NULL;
    }
    return wide;
}

// STUB: GetFullPathNameW's dynamically sized result, as in std's fill_utf16_buf.
static wchar_t *codex_path_full_windows(const wchar_t *path, int32_t *code) {
    DWORD capacity = 512;
    for (;;) {
        wchar_t *full = malloc((size_t)capacity * sizeof(wchar_t));
        if (!full) { *code = ERROR_NOT_ENOUGH_MEMORY; return NULL; }
        DWORD length = GetFullPathNameW(path, capacity, full, NULL);
        if (!length) { *code = (int32_t)GetLastError(); free(full); return NULL; }
        if (length < capacity) { full[length] = 0; return full; }
        free(full);
        if (length == UINT32_MAX) { *code = ERROR_NOT_ENOUGH_MEMORY; return NULL; }
        capacity = length + 1;
    }
}

// STUB: Rust 1.95 sys::path::windows::get_long_path. This takes ownership of
// path and preserves existing verbatim/NT names. Relative names become absolute
// before a verbatim prefix is added, so Windows does not reinterpret components.
static wchar_t *codex_path_get_long_windows(wchar_t *path, int prefer_verbatim, int32_t *code) {
    size_t length = wcslen(path) + 1;
    if ((length >= 5 && (!wmemcmp(path, L"\\\\?\\", 4) || !wmemcmp(path, L"\\??\\", 4)))
        || length == 1) return path;
    if (length < 248) {
        if (length >= 3 && path[0] != L'\\' && path[0] != L'/' && path[1] == L':'
            && (path[2] == 0 || path[2] == L'\\' || path[2] == L'/')) return path;
        if (length >= 3 && (path[0] == L'\\' || path[0] == L'/')
            && (path[1] == L'\\' || path[1] == L'/')) return path;
    }
    wchar_t *full = codex_path_full_windows(path, code);
    free(path);
    if (!full) return NULL;
    size_t full_length = wcslen(full);
    if (!prefer_verbatim && full_length + 1 < 248) return full;
    const wchar_t *prefix = L"";
    size_t skip = 0;
    if (full_length >= 3 && full[1] == L':' && full[2] == L'\\') {
        prefix = L"\\\\?\\";
    } else if (full_length >= 4 && !wmemcmp(full, L"\\\\.\\", 4)) {
        prefix = L"\\\\?\\"; skip = 4;
    } else if (full_length >= 4 && (!wmemcmp(full, L"\\\\?\\", 4) || !wmemcmp(full, L"\\??\\", 4))) {
        return full;
    } else if (full_length >= 2 && full[0] == L'\\' && full[1] == L'\\') {
        prefix = L"\\\\?\\UNC\\"; skip = 2;
    }
    size_t prefix_length = wcslen(prefix);
    wchar_t *result = malloc((prefix_length + full_length - skip + 1) * sizeof(wchar_t));
    if (!result) { *code = ERROR_NOT_ENOUGH_MEMORY; free(full); return NULL; }
    memcpy(result, prefix, prefix_length * sizeof(wchar_t));
    memcpy(result + prefix_length, full + skip, (full_length - skip + 1) * sizeof(wchar_t));
    free(full);
    return result;
}

// STUB: Rust 1.95 sys::args::from_wide_to_user_path. Only remove disk or UNC
// prefixes when the short spelling round-trips through GetFullPathNameW intact;
// retain long paths, trailing dots/spaces, and other special verbatim components.
static wchar_t *codex_path_user_windows(wchar_t *path, int32_t *code) {
    size_t length = wcslen(path) + 1;
    if (length > 260) return path;
    wchar_t *candidate = NULL;
    int unc = 0;
    if (length >= 8 && !wmemcmp(path, L"\\\\?\\", 4) && path[5] == L':' && path[6] == L'\\') {
        candidate = path + 4;
    } else if (length >= 9 && !wmemcmp(path, L"\\\\?\\UNC\\", 8)) {
        path[6] = L'\\'; candidate = path + 6; unc = 1;
    } else {
        return codex_path_get_long_windows(path, 0, code);
    }
    wchar_t *full = codex_path_full_windows(candidate, code);
    if (!full) { free(path); return NULL; }
    if (!wcscmp(full, candidate)) { free(path); return full; }
    free(full);
    if (unc) path[6] = L'C';
    return path;
}

// STUB: Windows DirBuilder::mkdir uses maybe_verbatim before CreateDirectoryW.
static int32_t codex_path_mkdir(const char *path) {
    int32_t code = 0;
    wchar_t *wide = codex_path_wide(path, &code);
    if (!wide) return code;
    wide = codex_path_get_long_windows(wide, 1, &code);
    if (!wide) return code;
    BOOL ok = CreateDirectoryW(wide, NULL);
    code = ok ? 0 : (int32_t)GetLastError();
    free(wide);
    return code;
}

// STUB: Read the substitute name, retaining relative targets. Only absolute NT
// names pass through Rust's user-path conversion; other prefixes stay unchanged.
static int32_t codex_path_readlink_windows(const char *path, wchar_t **target) {
    *target = NULL;
    int32_t code = 0;
    wchar_t *wide = codex_path_wide(path, &code);
    if (!wide) return code;
    wide = codex_path_get_long_windows(wide, 1, &code);
    if (!wide) return code;
    HANDLE file = CreateFileW(wide, 0, FILE_SHARE_READ | FILE_SHARE_WRITE | FILE_SHARE_DELETE,
                             NULL, OPEN_EXISTING,
                             FILE_FLAG_OPEN_REPARSE_POINT | FILE_FLAG_BACKUP_SEMANTICS, NULL);
    code = file == INVALID_HANDLE_VALUE ? (int32_t)GetLastError() : 0;
    free(wide);
    if (code) return code;
    union { uint64_t align; unsigned char data[MAXIMUM_REPARSE_DATA_BUFFER_SIZE]; } buffer;
    DWORD count = 0;
    BOOL ok = DeviceIoControl(file, FSCTL_GET_REPARSE_POINT, NULL, 0, buffer.data,
                              sizeof(buffer.data), &count, NULL);
    DWORD failure = ok ? 0 : GetLastError();
    CloseHandle(file);
    if (failure) return failure;
    if (count < 16) return ERROR_INVALID_REPARSE_DATA;
    DWORD tag = 0;
    WORD offset = 0, length = 0;
    memcpy(&tag, buffer.data, sizeof(tag));
    memcpy(&offset, buffer.data + 8, sizeof(offset));
    memcpy(&length, buffer.data + 10, sizeof(length));
    size_t header;
    int relative = 0;
    if (tag == IO_REPARSE_TAG_SYMLINK) {
        if (count < 20) return ERROR_INVALID_REPARSE_DATA;
        DWORD flags;
        memcpy(&flags, buffer.data + 16, sizeof(flags));
        relative = (flags & 1) != 0;
        header = 20;
    } else if (tag == IO_REPARSE_TAG_MOUNT_POINT) {
        header = 16;
    } else {
        return -1; // Rust returns an uncategorized error without an OS code.
    }
    if ((offset & 1) || (length & 1) || header + offset + length > count)
        return ERROR_INVALID_REPARSE_DATA;
    size_t units = length / sizeof(wchar_t);
    wchar_t *result = calloc(units + 1, sizeof(wchar_t));
    if (!result) return ERROR_NOT_ENOUGH_MEMORY;
    memcpy(result, buffer.data + header + offset, length);
    if (!relative && units >= 4 && result[0] == L'\\' && result[1] == L'?'
        && result[2] == L'?' && result[3] == L'\\') {
        result[1] = L'\\';
        result = codex_path_user_windows(result, &code);
        if (!result) return code;
    }
    *target = result;
    return 0;
}

// STUB: Represented ErrorKind cases from Rust 1.95 sys::io::error::windows.
// Windows cancellation (ERROR_OPERATION_ABORTED) is TimedOut, not Interrupted.
static int32_t codex_path_error_kind(int32_t code) {
    if (code == ERROR_FILE_NOT_FOUND || code == ERROR_PATH_NOT_FOUND || code == ERROR_INVALID_DRIVE
        || code == ERROR_BAD_NETPATH || code == ERROR_BAD_NET_NAME) return 1;
    if (code == ERROR_ACCESS_DENIED || code == 10013 /* WSAEACCES */) return 2;
    if (code == ERROR_ALREADY_EXISTS || code == ERROR_FILE_EXISTS) return 3;
    if (code == ERROR_SEM_TIMEOUT || code == WAIT_TIMEOUT || code == ERROR_DRIVER_CANCEL_TIMEOUT
        || code == ERROR_OPERATION_ABORTED || code == ERROR_SERVICE_REQUEST_TIMEOUT
        || code == ERROR_COUNTER_TIMEOUT || code == ERROR_TIMEOUT
        || code == ERROR_RESOURCE_CALL_TIMED_OUT || code == ERROR_CTX_MODEM_RESPONSE_TIMEOUT
        || code == ERROR_CTX_CLIENT_QUERY_TIMEOUT || code == FRS_ERR_SYSVOL_POPULATE_TIMEOUT
        || code == ERROR_DS_TIMELIMIT_EXCEEDED || code == DNS_ERROR_RECORD_TIMED_OUT
        || code == ERROR_IPSEC_IKE_TIMED_OUT || code == 10060 /* WSAETIMEDOUT */) return 5;
#ifdef ERROR_RUNLEVEL_SWITCH_TIMEOUT
    if (code == ERROR_RUNLEVEL_SWITCH_TIMEOUT) return 5;
#endif
#ifdef ERROR_RUNLEVEL_SWITCH_AGENT_TIMEOUT
    if (code == ERROR_RUNLEVEL_SWITCH_AGENT_TIMEOUT) return 5;
#endif
    if (code == ERROR_CALL_NOT_IMPLEMENTED) return 6;
    if (code == 10035 /* WSAEWOULDBLOCK */) return 7;
    if (code == ERROR_INVALID_PARAMETER || code == 10022 /* WSAEINVAL */) return 8;
    if (code == ERROR_BROKEN_PIPE || code == ERROR_NO_DATA) return 9;
    return 0;
}
#else
#include <sys/stat.h>

// STUB: POSIX DirBuilder::mkdir preserves literal backslashes and mode 0777.
static int32_t codex_path_mkdir(const char *path) {
    return mkdir(path, 0777) == 0 ? 0 : errno;
}

// STUB: Represented ErrorKind cases from Rust 1.95 sys::io::error::unix.
static int32_t codex_path_error_kind(int32_t code) {
    if (code == ENOENT) return 1;
    if (code == EACCES || code == EPERM) return 2;
    if (code == EEXIST) return 3;
    if (code == EINTR) return 4;
    if (code == ETIMEDOUT) return 5;
    if (code == ENOSYS || code == EOPNOTSUPP) return 6;
    if (code == EAGAIN || code == EWOULDBLOCK) return 7;
    if (code == EINVAL) return 8;
    if (code == EPIPE) return 9;
    return 0;
}
#endif
#endif
