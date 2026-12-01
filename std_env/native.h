/* Selected Rust 1.95.0 std/src/sys/env/{unix,windows}.rs and
 * std/src/sys/pal/{unix,windows}/os.rs operations at
 * 59807616e1fa2540724bfbac14d7976d7e4a3860. The Rust MIT license is in
 * std_iter/LICENSE-RUST-MIT. This header is shared with std_process so its
 * native environ access uses the same lock in V's generated C translation unit.
 */
#ifndef CODEX_STD_ENV_NATIVE_H
#define CODEX_STD_ENV_NATIVE_H
#include <stdint.h>
#include <stddef.h>
#include <stdlib.h>
#include <string.h>
#include <errno.h>
#include <limits.h>

#ifdef _WIN32
#include <windows.h>

/* GetEnvironmentStringsW owns a snapshot. V copies its UTF-16 block into an
 * owned array before FreeEnvironmentStringsW so GC builds do not depend on a
 * lexical Drop hook. Parsing and Unicode validation remain lazy in V.
 */
static uint16_t *codex_std_env_windows_snapshot(size_t *length, int *error) {
    WCHAR *base = GetEnvironmentStringsW();
    if (!base) { *error = (int)GetLastError(); return NULL; }
    const WCHAR *end = base;
    while (*end) {
        while (*end) ++end;
        ++end;
    }
    *length = (size_t)(end - base) + 1;
    return (uint16_t *)base;
}

static void codex_std_env_windows_snapshot_free(uint16_t *base) {
    FreeEnvironmentStringsW((WCHAR *)base);
}

typedef DWORD (*CodexStdEnvFillWide)(void *, WCHAR *, DWORD);

/* sys/pal/windows/mod.rs::fill_utf16_buf, including the zero-length success
 * case, last-error reset, size hints, and ERROR_INSUFFICIENT_BUFFER retry.
 * The temporary native output is copied into V-owned storage at the FFI
 * boundary; Rust's closure instead consumes a borrowed native slice directly.
 */
static int codex_std_env_fill_utf16_buf(void *context, CodexStdEnvFillWide fill,
        uint16_t **output, size_t *length, int *error) {
    /* Start on the stack, then spill to the heap. 512 also works around
     * GetFullPathNameW's incorrect size hints for some short paths:
     * https://github.com/dylni/normpath/issues/5
     */
    WCHAR stack[512];
    WCHAR *heap = NULL;
    size_t capacity = 0;
    size_t n = 512;
    for (;;) {
        WCHAR *buffer = stack;
        if (n > 512) {
            if (n > capacity) {
                size_t grown = capacity > SIZE_MAX / 2 ? SIZE_MAX : capacity * 2;
                if (grown < n) grown = n;
                if (grown > UINT32_MAX) grown = UINT32_MAX;
                if (grown > SIZE_MAX / sizeof(WCHAR)) abort();
                WCHAR *replacement = (WCHAR *)realloc(heap, grown * sizeof(WCHAR));
                if (!replacement) abort();
                heap = replacement;
                capacity = grown;
            }
            /* Vec::reserve may provide more than requested. Use that capacity
             * while keeping the Windows API's u32 length representable.
             */
            n = capacity;
            buffer = heap;
        }
        /* These APIs return zero both for errors and for an empty value.
         * Reset last-error first so the two cases remain distinguishable.
         */
        SetLastError(0);
        size_t k = (size_t)fill(context, buffer, (DWORD)n);
        DWORD last_error = GetLastError();
        if (k == 0 && last_error != 0) {
            *error = (int)last_error;
            free(heap);
            return 0;
        }
        if (k == n && last_error == ERROR_INSUFFICIENT_BUFFER) {
            n = n > UINT32_MAX / 2 ? UINT32_MAX : n * 2;
        } else if (k > n) {
            n = k;
        } else if (k == n) {
            /* Source unreachable: success excludes NUL, failure includes it. */
            abort();
        } else {
            uint16_t *result = k ? (uint16_t *)malloc(k * sizeof(uint16_t)) : NULL;
            if (k && !result) abort();
            if (k) memcpy(result, buffer, k * sizeof(uint16_t));
            *output = result;
            *length = k;
            free(heap);
            return 1;
        }
    }
}

static DWORD codex_std_env_get_variable(void *name, WCHAR *buffer, DWORD length) {
    return GetEnvironmentVariableW((const WCHAR *)name, buffer, length);
}

static int codex_std_env_getenv_wide(const uint16_t *name,
        uint16_t **output, size_t *length, int *error) {
    return codex_std_env_fill_utf16_buf((void *)name, codex_std_env_get_variable,
                                      output, length, error);
}

static DWORD codex_std_env_module_filename(void *unused, WCHAR *buffer, DWORD length) {
    (void)unused;
    return GetModuleFileNameW(NULL, buffer, length);
}

static int codex_std_env_current_exe_wide(uint16_t **output, size_t *length, int *error) {
    return codex_std_env_fill_utf16_buf(NULL, codex_std_env_module_filename,
                                      output, length, error);
}

#else
#include <unistd.h>
#include <pthread.h>
#include <sys/types.h>
#include <sys/stat.h>
#if defined(__APPLE__)
#include <crt_externs.h>
#include <mach-o/dyld.h>
#endif
#if defined(__FreeBSD__) || defined(__DragonFly__) || defined(__NetBSD__) || defined(__OpenBSD__)
#include <sys/sysctl.h>
#endif

/* Rust ENV_LOCK is an RwLock whose poisoned guard is recovered. The native
 * adaptation uses one POSIX read/write lock. C has no Rust poisoning state;
 * failure to acquire/release the lock aborts instead of accessing environ
 * without the required synchronization.
 */
static pthread_rwlock_t codex_std_env_lock = PTHREAD_RWLOCK_INITIALIZER;
static void codex_std_env_read_lock(void) {
    if (pthread_rwlock_rdlock(&codex_std_env_lock) != 0) abort();
}
static void codex_std_env_read_unlock(void) {
    if (pthread_rwlock_unlock(&codex_std_env_lock) != 0) abort();
}
static void codex_std_env_write_lock(void) {
    if (pthread_rwlock_wrlock(&codex_std_env_lock) != 0) abort();
}
static void codex_std_env_write_unlock(void) {
    if (pthread_rwlock_unlock(&codex_std_env_lock) != 0) abort();
}

static char ***codex_std_env_environ(void) {
#if defined(__APPLE__)
    /* _NSGetEnviron is the documented alternative to environ and has existed
     * since the first macOS/iOS versions. environ has also been exposed by
     * libdyld/libSystem since macOS 10.8; the alternative costs very little
     * and may be slightly better supported. crt_externs.h entered the iOS
     * 13 SDK. Neither option was verified by upstream against App Store
     * rejection; NSProcessInfo environment would add Foundation and its
     * system-wide environment lock if that ever becomes necessary.
     */
    return _NSGetEnviron();
#else
    /* The environ static is part of POSIX. */
    extern char **environ;
    return &environ;
#endif
}

typedef void (*CodexStdEnvPush)(void *, const char *, size_t, const char *, size_t);
typedef void (*CodexStdEnvValue)(void *, const char *, size_t);

/* sys/env/unix.rs::env. The callback creates the two V-owned byte buffers
 * while the read lock still protects the borrowed C strings; no native
 * environment pointer escapes the call.
 */
static void codex_std_env_snapshot(void *context, CodexStdEnvPush push) {
    codex_std_env_read_lock();
    char **cursor = *codex_std_env_environ();
    if (cursor) {
        while (*cursor) {
            const char *line = *cursor++;
            size_t length = strlen(line);
            /* Copied from glibc: names cannot be empty, but may start with
             * '='. Search after the first byte, and skip malformed lines.
             */
            const char *separator = length ? (const char *)memchr(line + 1, '=', length - 1) : NULL;
            if (separator) {
                size_t name_length = (size_t)(separator - line);
                push(context, line, name_length, separator + 1, length - name_length - 1);
            }
        }
    }
    codex_std_env_read_unlock();
}

static int codex_std_env_getenv(const char *name, void *context, CodexStdEnvValue copy) {
    codex_std_env_read_lock();
    const char *value = getenv(name);
    int found = value != NULL;
    if (found) copy(context, value, strlen(value));
    codex_std_env_read_unlock();
    return found;
}

/* sys/fs/unix.rs::readlink uses capacity 256 and Vec::reserve(1) whenever
 * readlink fills it exactly. The returned bytes do not contain a terminator.
 */
static int codex_std_env_readlink(const char *path, unsigned char **output,
        size_t *length, int *error) {
    size_t capacity = 256;
    unsigned char *buffer = (unsigned char *)malloc(capacity);
    if (!buffer) abort();
    for (;;) {
        ssize_t count = readlink(path, (char *)buffer, capacity);
        if (count < 0) { *error = errno; free(buffer); return 0; }
        if ((size_t)count != capacity) {
            /* Vec::shrink_to_fit releases spare capacity before returning.
             * Its allocation failure follows the source OOM abort path.
             */
            if (count == 0) {
                free(buffer);
                buffer = NULL;
            } else {
                unsigned char *shrunk = (unsigned char *)realloc(buffer, (size_t)count);
                if (!shrunk) abort();
                buffer = shrunk;
            }
            *output = buffer;
            *length = (size_t)count;
            return 1;
        }
        /* Trigger Vec's capacity growth by requiring one more byte. */
        if (capacity > SIZE_MAX / 2) abort();
        capacity *= 2;
        unsigned char *grown = (unsigned char *)realloc(buffer, capacity);
        if (!grown) abort();
        buffer = grown;
    }
}

static int codex_std_env_current_exe(unsigned char **output, size_t *length,
        int *error, const char **message) {
#if defined(__linux__) || defined(__ANDROID__) || defined(__CYGWIN__) || defined(__GNU__) || defined(__EMSCRIPTEN__)
    int success = codex_std_env_readlink("/proc/self/exe", output, length, error);
    if (!success && *error == ENOENT)
        *message = "no /proc/self/exe available. Is /proc mounted?";
    return success;
#elif defined(__APPLE__)
    uint32_t size = 0;
    (void)_NSGetExecutablePath(NULL, &size);
    if (size == 0) { *error = errno; return 0; }
    unsigned char *buffer = (unsigned char *)malloc(size);
    if (!buffer) abort();
    if (_NSGetExecutablePath((char *)buffer, &size) != 0) {
        *error = errno; free(buffer); return 0;
    }
    *output = buffer;
    *length = (size_t)size - 1; /* Chop off trailing NUL. */
    return 1;
#elif defined(__FreeBSD__) || defined(__DragonFly__)
    int mib[] = { CTL_KERN, KERN_PROC, KERN_PROC_PATHNAME, -1 };
    size_t size = 0;
    if (sysctl(mib, 4, NULL, &size, NULL, 0) != 0 || size == 0) {
        *error = errno; return 0;
    }
    unsigned char *buffer = (unsigned char *)malloc(size);
    if (!buffer) abort();
    if (sysctl(mib, 4, buffer, &size, NULL, 0) != 0 || size == 0) {
        *error = errno; free(buffer); return 0;
    }
    *output = buffer;
    *length = size - 1; /* Chop off trailing NUL. */
    return 1;
#elif defined(__NetBSD__)
    int mib[] = { CTL_KERN, KERN_PROC_ARGS, -1, KERN_PROC_PATHNAME };
    size_t size = 0;
    if (sysctl(mib, 4, NULL, &size, NULL, 0) == 0 && size > 1) {
        unsigned char *buffer = (unsigned char *)malloc(size);
        if (!buffer) abort();
        if (sysctl(mib, 4, buffer, &size, NULL, 0) == 0) {
            *output = buffer; *length = size - 1; return 1;
        }
        free(buffer);
    }
    /* Source sysctl().or_else(procfs) discards the first error. */
    struct stat status;
    if (stat("/proc/curproc/exe", &status) == 0 && S_ISREG(status.st_mode))
        return codex_std_env_readlink("/proc/curproc/exe", output, length, error);
    *message = "/proc/curproc/exe doesn't point to regular file.";
    return 0;
#elif defined(__OpenBSD__)
    int mib[] = { CTL_KERN, KERN_PROC_ARGS, getpid(), KERN_PROC_ARGV };
    size_t size = 0;
    if (sysctl(mib, 4, NULL, &size, NULL, 0) != 0) { *error = errno; return 0; }
    char **argv = (char **)malloc(size);
    if (!argv && size) abort();
    if (sysctl(mib, 4, argv, &size, NULL, 0) != 0) {
        *error = errno; free(argv); return 0;
    }
    if (!argv || !argv[0]) {
        free(argv); *message = "no current exe available"; return 0;
    }
    char *name = argv[0];
    char *path;
    if (name[0] == '.' || strchr(name, '/')) {
        path = realpath(name, NULL);
        if (!path) { *error = errno; free(argv); return 0; }
    } else {
        path = strdup(name);
        if (!path) abort();
    }
    free(argv);
    *output = (unsigned char *)path;
    *length = strlen(path);
    return 1;
#else
#error "The selected Rust current_exe native mapping needs its platform-specific source translation on this target."
#endif
}
#endif
#endif
