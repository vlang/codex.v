// STUB: Native std::fs::canonicalize boundary used by utils/home-dir.
#ifndef CODEX_HOME_DIR_CANONICALIZE_H
#define CODEX_HOME_DIR_CANONICALIZE_H
#include <stdint.h>
#include <stdlib.h>
#include <errno.h>
#ifdef _WIN32
#include <windows.h>
#include "../std_fs/path_utils_native.h"

// STUB: Follow links through a file handle and retain Rust's extended-length path prefix.
static char *codex_home_dir_canonicalize(const char *path, int32_t *code, int32_t *kind) {
    *code = 0;
    *kind = 0;
    int count = MultiByteToWideChar(CP_UTF8, MB_ERR_INVALID_CHARS, path, -1, NULL, 0);
    if (!count) { *code = (int32_t)GetLastError(); *kind = 2; return NULL; }
    wchar_t *wide = (wchar_t *)malloc((size_t)count * sizeof(wchar_t));
    if (!wide) { *code = ERROR_NOT_ENOUGH_MEMORY; return NULL; }
    if (!MultiByteToWideChar(CP_UTF8, MB_ERR_INVALID_CHARS, path, -1, wide, count)) {
        *code = (int32_t)GetLastError();
        *kind = 2;
        free(wide);
        return NULL;
    }
    // std::fs::canonicalize opens its input through maybe_verbatim. Keep the
    // extended prefix returned by GetFinalPathNameByHandleW unchanged below.
    wide = codex_path_get_long_windows(wide, 1, code);
    if (!wide) {
        int error_kind = codex_path_error_kind(*code);
        *kind = error_kind == 1 ? 1 : error_kind == 8 ? 2 : error_kind == 2 ? 3 : 0;
        return NULL;
    }
    HANDLE file = CreateFileW(wide, 0, FILE_SHARE_READ | FILE_SHARE_WRITE | FILE_SHARE_DELETE,
                             NULL, OPEN_EXISTING, FILE_FLAG_BACKUP_SEMANTICS, NULL);
    DWORD error = file == INVALID_HANDLE_VALUE ? GetLastError() : 0;
    free(wide);
    char *result = NULL;
    if (!error) {
        DWORD size = GetFinalPathNameByHandleW(file, NULL, 0, 0);
        if (!size) {
            error = GetLastError();
        } else {
            wchar_t *resolved = (wchar_t *)malloc(((size_t)size + 1) * sizeof(wchar_t));
            if (!resolved) {
                error = ERROR_NOT_ENOUGH_MEMORY;
            } else {
                DWORD written = GetFinalPathNameByHandleW(file, resolved, size + 1, 0);
                if (!written) {
                    error = GetLastError();
                } else if (written > size) {
                    error = ERROR_INSUFFICIENT_BUFFER;
                } else {
                    int bytes = WideCharToMultiByte(CP_UTF8, 0, resolved, -1, NULL, 0, NULL, NULL);
                    if (!bytes) {
                        error = GetLastError();
                    } else {
                        result = (char *)malloc((size_t)bytes);
                        if (!result) {
                            error = ERROR_NOT_ENOUGH_MEMORY;
                        } else if (!WideCharToMultiByte(CP_UTF8, 0, resolved, -1,
                                                       result, bytes, NULL, NULL)) {
                            error = GetLastError();
                            free(result);
                            result = NULL;
                        }
                    }
                }
                free(resolved);
            }
        }
        CloseHandle(file);
    }
    *code = (int32_t)error;
    int error_kind = codex_path_error_kind((int32_t)error);
    *kind = error_kind == 1 ? 1 : error_kind == 8 ? 2 : error_kind == 2 ? 3 : 0;
    return result;
}
#else
// STUB: POSIX realpath returns NULL on failure and allocates the canonical path on success.
static char *codex_home_dir_canonicalize(const char *path, int32_t *code, int32_t *kind) {
    char *result = realpath(path, NULL);
    int error = result == NULL ? errno : 0;
    *code = (int32_t)error;
    *kind = error == ENOENT ? 1 : error == EINVAL ? 2 :
            error == EACCES || error == EPERM ? 3 : 0;
    return result;
}
#endif

// STUB: free the allocation returned by the platform canonicalization operation.
static void codex_home_dir_free_canonical(char *path) { free(path); }
#endif
