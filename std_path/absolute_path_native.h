// STUB: Native current-directory and metadata boundaries for utils/absolute-path.
#ifndef CODEX_ABSOLUTE_PATH_NATIVE_H
#define CODEX_ABSOLUTE_PATH_NATIVE_H
#include <stdint.h>
#include <stdlib.h>
#include <errno.h>
#ifdef _WIN32
#include <windows.h>
#include "../std_fs/path_utils_native.h"

// STUB: Fallible Windows std::env::current_dir with dynamically sized storage.
static char *codex_absolute_path_cwd(int32_t *code) {
    DWORD size = GetCurrentDirectoryW(0, NULL);
    if (!size) { *code = (int32_t)GetLastError(); return NULL; }
    wchar_t *wide = (wchar_t *)malloc((size_t)size * sizeof(wchar_t));
    if (!wide) { *code = ERROR_NOT_ENOUGH_MEMORY; return NULL; }
    DWORD written = GetCurrentDirectoryW(size, wide);
    if (!written || written >= size) {
        *code = written ? ERROR_INSUFFICIENT_BUFFER : (int32_t)GetLastError();
        free(wide); return NULL;
    }
    int bytes = WideCharToMultiByte(CP_UTF8, WC_ERR_INVALID_CHARS, wide, -1, NULL, 0, NULL, NULL);
    if (!bytes) { *code = (int32_t)GetLastError(); free(wide); return NULL; }
    char *result = (char *)malloc((size_t)bytes);
    if (!result) { *code = ERROR_NOT_ENOUGH_MEMORY; free(wide); return NULL; }
    if (!WideCharToMultiByte(CP_UTF8, WC_ERR_INVALID_CHARS, wide, -1, result, bytes, NULL, NULL)) {
        *code = (int32_t)GetLastError(); free(wide); free(result); return NULL;
    }
    free(wide); *code = 0; return result;
}

// STUB: Follow ordinary metadata queries, but open the reparse point itself for lstat.
// Rust regards symbolic links and junctions as symlinks, not every reparse point.
static int32_t codex_absolute_path_type(const char *path, int32_t follow, int32_t *bits) {
    int count = MultiByteToWideChar(CP_UTF8, MB_ERR_INVALID_CHARS, path, -1, NULL, 0);
    if (!count) return (int32_t)GetLastError();
    wchar_t *wide = (wchar_t *)malloc((size_t)count * sizeof(wchar_t));
    if (!wide) return ERROR_NOT_ENOUGH_MEMORY;
    if (!MultiByteToWideChar(CP_UTF8, MB_ERR_INVALID_CHARS, path, -1, wide, count)) {
        DWORD code = GetLastError(); free(wide); return (int32_t)code;
    }
    // std metadata/readlink opens use maybe_verbatim, including long inputs.
    int32_t path_code = 0;
    wide = codex_path_get_long_windows(wide, 1, &path_code);
    if (!wide) return path_code;
    HANDLE handle = CreateFileW(wide, 0, FILE_SHARE_READ | FILE_SHARE_WRITE | FILE_SHARE_DELETE,
        NULL, OPEN_EXISTING, FILE_FLAG_BACKUP_SEMANTICS | (follow ? 0 : FILE_FLAG_OPEN_REPARSE_POINT), NULL);
    DWORD open_error = handle == INVALID_HANDLE_VALUE ? GetLastError() : 0;
    free(wide);
    if (open_error) return (int32_t)open_error;
    FILE_ATTRIBUTE_TAG_INFO info;
    if (!GetFileInformationByHandleEx(handle, FileAttributeTagInfo, &info, sizeof(info))) {
        DWORD code = GetLastError(); CloseHandle(handle); return (int32_t)code;
    }
    int symlink = !follow && (info.FileAttributes & FILE_ATTRIBUTE_REPARSE_POINT) &&
        (info.ReparseTag == IO_REPARSE_TAG_SYMLINK || info.ReparseTag == IO_REPARSE_TAG_MOUNT_POINT);
    int directory = (info.FileAttributes & FILE_ATTRIBUTE_DIRECTORY) != 0;
    int regular = !directory && GetFileType(handle) == FILE_TYPE_DISK;
    *bits = symlink ? 4 : directory ? 2 : regular ? 1 : 0;
    CloseHandle(handle); return 0;
}
#else
#include <unistd.h>
#include <sys/stat.h>

// STUB: POSIX std::env::current_dir propagates getcwd failures.
static char *codex_absolute_path_cwd(int32_t *code) {
    char *result = getcwd(NULL, 0);
    *code = result ? 0 : errno;
    return result;
}

// STUB: POSIX metadata and symlink_metadata preserve regular/directory/link types.
static int32_t codex_absolute_path_type(const char *path, int32_t follow, int32_t *bits) {
    struct stat info;
    if ((follow ? stat(path, &info) : lstat(path, &info)) != 0) return errno;
    *bits = S_ISREG(info.st_mode) ? 1 : S_ISDIR(info.st_mode) ? 2 : S_ISLNK(info.st_mode) ? 4 : 0;
    return 0;
}
#endif
// STUB: Matching native allocator release.
static void codex_absolute_path_free(char *value) { free(value); }
#endif
