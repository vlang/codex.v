// STUB: Native std::fs::metadata and Path::try_exists boundary used by startup preflight.
#ifndef CODEX_STARTUP_PREFLIGHT_STAT_H
#define CODEX_STARTUP_PREFLIGHT_STAT_H
#include <stdint.h>
#include <errno.h>
#include "../std_fs/path_utils_native.h"

// STUB: Preserve the legacy preflight kind tags while sharing Rust's native
// classification: NotFound=1, InvalidInput=2, PermissionDenied=3, other=0.
static int32_t codex_preflight_error_kind(int32_t code) {
    int32_t classified = codex_path_error_kind(code);
    return classified == 1 ? 1 : classified == 8 ? 2 : classified == 2 ? 3 : 0;
}
#ifdef _WIN32
#include <windows.h>
#include <stdlib.h>
// STUB: Follow Windows reparse points and preserve native errors, including dangling links.
static int32_t codex_preflight_stat(const char *path, int32_t *directory, int32_t *kind) {
    int32_t code = 0;
    wchar_t *wide = codex_path_wide(path, &code);
    if (!wide) { *kind = codex_preflight_error_kind(code); return code; }
    // std::fs::metadata opens through maybe_verbatim, including long inputs.
    wide = codex_path_get_long_windows(wide, 1, &code);
    if (!wide) { *kind = codex_preflight_error_kind(code); return code; }
    HANDLE file = CreateFileW(wide, FILE_READ_ATTRIBUTES,
        FILE_SHARE_READ | FILE_SHARE_WRITE | FILE_SHARE_DELETE, NULL, OPEN_EXISTING,
        FILE_FLAG_BACKUP_SEMANTICS, NULL);
    DWORD error = file == INVALID_HANDLE_VALUE ? GetLastError() : 0;
    free(wide);
    if (!error) {
        BY_HANDLE_FILE_INFORMATION info;
        if (!GetFileInformationByHandle(file, &info)) error = GetLastError();
        else *directory = (info.dwFileAttributes & FILE_ATTRIBUTE_DIRECTORY) != 0;
        CloseHandle(file);
    }
    *kind = codex_preflight_error_kind((int32_t)error);
    return (int32_t)error;
}
#else
#include <sys/stat.h>
// STUB: stat follows symlinks; only ENOENT is NotFound, while ENOTDIR remains ambiguous.
static int32_t codex_preflight_stat(const char *path, int32_t *directory, int32_t *kind) {
    struct stat info;
    if (stat(path, &info) == 0) { *directory = S_ISDIR(info.st_mode); *kind = 0; return 0; }
    int code = errno;
    *kind = codex_preflight_error_kind((int32_t)code);
    return (int32_t)code;
}
#endif
#endif
