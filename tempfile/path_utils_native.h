// STUB: tempfile's native file owner used by utils/path-utils atomic writes.
#ifndef CODEX_NAMED_TEMP_NATIVE_H
#define CODEX_NAMED_TEMP_NATIVE_H
#include <stdlib.h>
#include <stdint.h>
#include <string.h>
#include <errno.h>
#ifdef _WIN32
#include <windows.h>
#include "../std_fs/path_utils_native.h"
// STUB: Windows file handle and retained TempPath ownership.
typedef struct { HANDLE file; wchar_t *path; int persisted; } codex_named_temp;
#else
#include <fcntl.h>
#include <unistd.h>
#include <stdio.h>
// STUB: POSIX file descriptor and retained TempPath ownership.
typedef struct { int file; char *path; int persisted; } codex_named_temp;
#endif

// STUB: tempfile's platform create_named with exclusive creation and private mode.
static void *codex_named_temp_create(const char *path, int32_t *code) {
    *code = 0;
    codex_named_temp *owner = calloc(1, sizeof(*owner));
#ifdef _WIN32
    if (!owner) { *code = ERROR_NOT_ENOUGH_MEMORY; return NULL; }
    owner->path = codex_path_wide(path, code);
    if (!owner->path) { free(owner); return NULL; }
    // std::fs::OpenOptions uses maybe_verbatim; tempfile retains the original
    // absolute spelling for its own persist implementation.
    wchar_t *open_path = codex_path_wide(path, code);
    if (!open_path) { free(owner->path); free(owner); return NULL; }
    open_path = codex_path_get_long_windows(open_path, 1, code);
    if (!open_path) { free(owner->path); free(owner); return NULL; }
    owner->file = CreateFileW(open_path, GENERIC_READ | GENERIC_WRITE,
                              FILE_SHARE_READ | FILE_SHARE_WRITE | FILE_SHARE_DELETE,
                              NULL, CREATE_NEW, FILE_ATTRIBUTE_TEMPORARY, NULL);
    *code = owner->file == INVALID_HANDLE_VALUE ? (int32_t)GetLastError() : 0;
    free(open_path);
    if (owner->file == INVALID_HANDLE_VALUE) {
        free(owner->path); free(owner); return NULL;
    }
#else
    if (!owner) { *code = ENOMEM; return NULL; }
    owner->path = strdup(path);
    if (!owner->path) { *code = ENOMEM; free(owner); return NULL; }
    do { owner->file = open(path, O_CREAT | O_EXCL | O_RDWR | O_CLOEXEC, 0600); }
    while (owner->file < 0 && errno == EINTR);
    if (owner->file < 0) {
        *code = errno; free(owner->path); free(owner); return NULL;
    }
#endif
    return owner;
}

// STUB: std::io::Write::write_all retries interrupted and short native writes.
static int32_t codex_named_temp_write(void *native, const unsigned char *bytes, size_t length) {
    codex_named_temp *owner = native;
#ifdef _WIN32
    if (!owner) return ERROR_INVALID_HANDLE;
#else
    if (!owner) return EBADF;
#endif
    size_t offset = 0;
    while (offset < length) {
#ifdef _WIN32
        DWORD amount = length - offset > 0xffffffffu ? 0xffffffffu : (DWORD)(length - offset);
        DWORD written = 0;
        if (!WriteFile(owner->file, bytes + offset, amount, &written, NULL))
            return (int32_t)GetLastError();
        if (!written) return ERROR_WRITE_FAULT;
#else
        ssize_t written = write(owner->file, bytes + offset, length - offset);
        if (written < 0) { if (errno == EINTR) continue; return errno; }
        if (!written) return EIO;
#endif
        offset += (size_t)written;
    }
    return 0;
}

// STUB: tempfile's overwrite=true persist keeps the old owner on rename failure.
static int32_t codex_named_temp_persist(void *native, const char *path) {
    codex_named_temp *owner = native;
#ifdef _WIN32
    if (!owner || owner->persisted) return ERROR_INVALID_PARAMETER;
    int32_t code = 0;
    // tempfile 3.27 uses raw wide absolute names here, not maybe_verbatim.
    wchar_t *target = codex_path_wide(path, &code);
    if (!target) return code;
    if (!SetFileAttributesW(owner->path, FILE_ATTRIBUTE_NORMAL)) {
        code = (int32_t)GetLastError(); free(target); return code;
    }
    BOOL ok = MoveFileExW(owner->path, target, MOVEFILE_REPLACE_EXISTING);
    code = ok ? 0 : (int32_t)GetLastError();
    free(target);
    if (code) {
        // Restore the temporary hint after failure; retain the rename error.
        SetFileAttributesW(owner->path, FILE_ATTRIBUTE_TEMPORARY);
        return code;
    }
#else
    if (!owner || owner->persisted) return EINVAL;
    if (rename(owner->path, path) != 0) return errno;
#endif
    owner->persisted = 1;
    return 0;
}

// STUB: File/TempPath Drop, closing before removing an unpersisted temporary name.
static void codex_named_temp_close(void *native) {
    codex_named_temp *owner = native;
    if (!owner) return;
#ifdef _WIN32
    CloseHandle(owner->file);
    if (!owner->persisted) {
        // TempPath::drop delegates std::fs::remove_file, which uses maybe_verbatim.
        int32_t code = 0;
        size_t length = wcslen(owner->path) + 1;
        wchar_t *path = malloc(length * sizeof(wchar_t));
        if (path) {
            memcpy(path, owner->path, length * sizeof(wchar_t));
            path = codex_path_get_long_windows(path, 1, &code);
            if (path) { DeleteFileW(path); free(path); }
        }
    }
#else
    close(owner->file);
    if (!owner->persisted) unlink(owner->path);
#endif
    free(owner->path);
    free(owner);
}
#endif
