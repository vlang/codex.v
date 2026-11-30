#ifndef CODEX_STD_PROCESS_NATIVE_WINDOWS_H
#define CODEX_STD_PROCESS_NATIVE_WINDOWS_H

/*
 * Translated from Rust 1.95.0, rust-lang/rust
 * 59807616e1fa2540724bfbac14d7976d7e4a3860:
 * std/sys/process/windows.rs and windows/child_pipe.rs, with the selected
 * args/windows.rs, path/windows.rs, path.rs, handle.rs and WTF-8 dependencies.
 *
 * Scalar/string helpers are portable so original command-line tests execute
 * on every host. Native Windows APIs remain under _WIN32.
 *
 * Output ABI error_tag: 0 = raw native error (returned intact as int32_t).
 * 1 InvalidInput: "program path has no file name"
 * 2 NotFound: "program not found"
 * 3 InvalidInput: "batch file arguments are invalid"
 * 4 InvalidInput: Windows filename contains a double quote or trailing backslash.
 * 5 InvalidInput: "nul byte found in provided data"
 * 6 InvalidInput: "strings passed to WinAPI cannot contain NULs"
 * 7 OutOfMemory: ErrorKind::OutOfMemory ("out of memory"), during read_to_end.
 */
#include <stdint.h>
#include <stddef.h>
#include <stdlib.h>
#include <string.h>
#include <limits.h>
#include <stdio.h>

typedef struct {
    uint16_t *data;
    size_t len;
    size_t cap;
} CodexWinBuf;

static void cpw_reserve(CodexWinBuf *buf, size_t additional) {
    if (additional > SIZE_MAX - buf->len) abort();
    size_t required = buf->len + additional;
    if (required <= buf->cap) return;
    /* RawVec::grow_amortized doubles first; a too-large layout then fails. */
    size_t capacity = buf->cap * 2;
    if (capacity < required) capacity = required;
    if (capacity < 4) capacity = 4;
    if (capacity > PTRDIFF_MAX / sizeof(uint16_t)) abort();
    void *data = realloc(buf->data, capacity * sizeof(uint16_t));
    /* Vec's infallible allocation path aborts on allocation failure. */
    if (!data) abort();
    buf->data = (uint16_t *)data;
    buf->cap = capacity;
}

static void cpw_push(CodexWinBuf *buf, uint16_t ch) {
    cpw_reserve(buf, 1);
    buf->data[buf->len++] = ch;
}

static void cpw_extend(CodexWinBuf *buf, const uint16_t *data, size_t len) {
    cpw_reserve(buf, len);
    if (len) memcpy(buf->data + buf->len, data, len * sizeof(uint16_t));
    buf->len += len;
}

static void cpw_ascii(CodexWinBuf *buf, const char *text) {
    for (; *text; ++text) cpw_push(buf, (unsigned char)*text);
}

static void cpw_free(CodexWinBuf *buf) {
    free(buf->data);
    memset(buf, 0, sizeof(*buf));
}

/*
 * core::str::validations::next_code_point, used by Wtf8CodePoints.
 * Safety: bytes originate in OsStr and therefore are valid UTF-8 or WTF-8.
 * Unlike MultiByteToWideChar, this retains unpaired surrogate code points.
 */
static uint32_t cpw_next_code_point(const unsigned char *bytes, size_t *index) {
    unsigned char x = bytes[(*index)++];
    if (x < 128) return x;
    uint32_t init = x & 0x1f;
    unsigned char y = bytes[(*index)++];
    uint32_t ch = (init << 6) | (y & 0x3f);
    if (x >= 0xe0) {
        unsigned char z = bytes[(*index)++];
        uint32_t y_z = ((uint32_t)(y & 0x3f) << 6) | (z & 0x3f);
        ch = (init << 12) | y_z;
        if (x >= 0xf0) {
            unsigned char w = bytes[(*index)++];
            ch = ((init & 7) << 18) | (y_z << 6) | (w & 0x3f);
        }
    }
    return ch;
}

/* EncodeWide yields one UTF-16 unit or a surrogate pair for each code point. */
static CodexWinBuf cpw_encode_wide(const char *text, size_t len) {
    CodexWinBuf result = {0};
    cpw_reserve(&result, len);
    size_t index = 0;
    while (index < len) {
        uint32_t ch = cpw_next_code_point((const unsigned char *)text, &index);
        if (ch < 0x10000) {
            cpw_push(&result, (uint16_t)ch);
        } else {
            ch -= 0x10000;
            cpw_push(&result, (uint16_t)(0xd800 | (ch >> 10)));
            cpw_push(&result, (uint16_t)(0xdc00 | (ch & 0x3ff)));
        }
    }
    return result;
}

static int cpw_has_nul(const char *text, size_t len) {
    return len && memchr(text, 0, len) != NULL;
}

/* Arg::Regular selects Auto/Always; Arg::Raw selects Never. */
static int cpw_append_arg(CodexWinBuf *cmd, const char *arg, size_t len,
                          int raw, int force_quotes) {
    if (cpw_has_nul(arg, len)) return 5;
    /*
     * If an argument has 0 characters then we need to quote it to ensure
     * that it actually gets passed through on the command line or otherwise
     * it will be dropped entirely when parsed on the other end.
     */
    int quote = !raw && (force_quotes || len == 0 ||
        memchr(arg, ' ', len) != NULL || memchr(arg, '\t', len) != NULL);
    int escape = !raw;
    if (quote) cpw_push(cmd, '"');
    CodexWinBuf wide = cpw_encode_wide(arg, len);
    size_t backslashes = 0;
    for (size_t i = 0; i < wide.len; ++i) {
        uint16_t x = wide.data[i];
        if (escape) {
            if (x == '\\') {
                ++backslashes;
            } else {
                if (x == '"') {
                    /* Add n+1 backslashes to total 2n+1 before internal '"'. */
                    for (size_t n = 0; n <= backslashes; ++n) cpw_push(cmd, '\\');
                }
                backslashes = 0;
            }
        }
        cpw_push(cmd, x);
    }
    cpw_free(&wide);
    if (quote) {
        /* Add n backslashes to total 2n before ending '"'. */
        for (size_t n = 0; n < backslashes; ++n) cpw_push(cmd, '\\');
        cpw_push(cmd, '"');
    }
    return 0;
}

static int cpw_append_bat_arg(CodexWinBuf *cmd, const char *arg, size_t len, int quote) {
    if (cpw_has_nul(arg, len)) return 5;
    /*
     * Quote empty arguments so parsing does not drop them.
     * Also quote arguments ending in '\' to guard against bat usage such as
     * "%~2": otherwise a trailing slash escapes that forced closing quote.
     */
    if (len == 0 || arg[len - 1] == '\\') quote = 1;
    size_t index = 0;
    while (index < len) {
        uint32_t cp = cpw_next_code_point((const unsigned char *)arg, &index);
        if (cp >= 0xd800 && cp <= 0xdfff) continue; /* CodePoint::to_char is None. */
        /*
         * Rather than finding every ASCII symbol that needs quoting, only
         * known-good ASCII symbols are left unquoted. Unicode control blocks
         * are quoted too. An unquoted '\' is fine if the rest is unquoted.
         */
        int alphanumeric = (cp >= 'a' && cp <= 'z') || (cp >= 'A' && cp <= 'Z') ||
                           (cp >= '0' && cp <= '9');
        int ascii_needs_quotes = cp < 128 &&
            !(alphanumeric || strchr("#$*+-./:?@\\_", (int)cp) != NULL);
        int control = cp <= 0x1f || (cp >= 0x7f && cp <= 0x9f);
        if (ascii_needs_quotes || control) quote = 1;
    }
    if (quote) cpw_push(cmd, '"');
    /* Escape '\' only when followed by '"'. Escape '"' by doubling it. */
    CodexWinBuf wide = cpw_encode_wide(arg, len);
    size_t backslashes = 0;
    for (size_t i = 0; i < wide.len; ++i) {
        uint16_t x = wide.data[i];
        if (x == '\\') {
            ++backslashes;
        } else {
            if (x == '"') {
                /* Add n backslashes to total 2n before internal '"'. */
                for (size_t n = 0; n < backslashes; ++n) cpw_push(cmd, '\\');
                /* An additional double quote acts as an escape. */
                cpw_push(cmd, '"');
            } else if (x == '%' || x == '\r') {
                /*
                 * yt-dlp hack: replace '%' with "%%cd:~,%", preventing %VAR%
                 * expansion. cmd supports %variable:~start_index,end_index%.
                 * cd is the built-in current-directory variable, so it always
                 * exists. Omitting both indices creates a zero-length
                 * substring: this no-op distracts cmd.exe from expanding
                 * variables in the argument.
                 */
                cpw_ascii(cmd, "%%cd:~,");
            }
            backslashes = 0;
        }
        cpw_push(cmd, x);
    }
    cpw_free(&wide);
    if (quote) {
        /* Add n backslashes to total 2n before ending '"'. */
        for (size_t n = 0; n < backslashes; ++n) cpw_push(cmd, '\\');
        cpw_push(cmd, '"');
    }
    return 0;
}

/*
 * Produces a wide string without terminating null.
 * argv[0] holds the program; the remaining entries are source Arg values.
 */
static int cpw_make_command_line(const char *program, size_t program_len,
        char **argv, const size_t *lengths, const unsigned char *raw,
        int force_quotes, CodexWinBuf *cmd) {
    /*
     * Encode the command and arguments so the spawned process can recover
     * them using CommandLineToArgvW. Always quote the program to avoid
     * ambiguity. Quotes in arg0 are not escaped: file paths cannot use them.
     */
    cpw_push(cmd, '"');
    CodexWinBuf wide = cpw_encode_wide(program, program_len);
    cpw_extend(cmd, wide.data, wide.len);
    cpw_free(&wide);
    cpw_push(cmd, '"');
    for (size_t i = 1; argv && argv[i]; ++i) {
        cpw_push(cmd, ' ');
        int tag = cpw_append_arg(cmd, argv[i], lengths[i], raw ? raw[i] : 0, force_quotes);
        if (tag) return tag;
    }
    return 0;
}

static int cpw_make_bat_command_line(const uint16_t *script, size_t script_len,
        char **argv, const size_t *lengths, const unsigned char *raw,
        int force_quotes, CodexWinBuf *cmd) {
    /*
     * Set the start to cmd.exe /c " with an extra surrounding quote pair.
     * /e:ON enables command extensions, essential for the '%' hack.
     */
    cpw_ascii(cmd, "cmd.exe /e:ON /v:OFF /d /c \"");
    cpw_push(cmd, '"');
    /*
     * Windows file names cannot contain '"' or end in '\'.
     * The source inspects the supplied slice before stripping its optional NUL.
     */
    for (size_t i = 0; i < script_len; ++i) {
        if (script[i] == '"') return 4;
    }
    if (script_len && script[script_len - 1] == '\\') return 4;
    size_t end = script_len && script[script_len - 1] == 0 ? script_len - 1 : script_len;
    cpw_extend(cmd, script, end);
    cpw_push(cmd, '"');
    /*
     * FIXME: The source requests tests proving that batch scripts reconstruct
     * these arguments correctly by default.
     */
    for (size_t i = 1; argv && argv[i]; ++i) {
        cpw_push(cmd, ' ');
        int tag;
        if (!raw || !raw[i]) {
            /* Disallow CR and LF because they may truncate the arguments. */
            if (memchr(argv[i], '\r', lengths[i]) || memchr(argv[i], '\n', lengths[i])) return 3;
            tag = cpw_append_bat_arg(cmd, argv[i], lengths[i], force_quotes);
        } else {
            /* Raw arguments are passed as-is; their handling is the caller's responsibility. */
            tag = cpw_append_arg(cmd, argv[i], lengths[i], 1, force_quotes);
        }
        if (tag) return tag;
    }
    /* Close the quote left open at the beginning. */
    cpw_push(cmd, '"');
    return 0;
}

static int cpw_sep(uint16_t ch) { return ch == '/' || ch == '\\'; }
static int cpw_ascii_alpha(uint16_t ch) {
    return (ch >= 'A' && ch <= 'Z') || (ch >= 'a' && ch <= 'z');
}
static int cpw_starts(const uint16_t *data, size_t len, const char *ascii) {
    size_t n = strlen(ascii);
    if (len < n) return 0;
    for (size_t i = 0; i < n; ++i) if (data[i] != (unsigned char)ascii[i]) return 0;
    return 1;
}
static size_t cpw_component_end(const uint16_t *path, size_t len, size_t start, int verbatim) {
    while (start < len && (verbatim ? path[start] != '\\' : !cpw_sep(path[start]))) ++start;
    return start;
}

typedef struct {
    size_t len;
    int verbatim;
    int disk; /* Prefix::is_drive is true only for Disk, not VerbatimDisk. */
} CodexWinPrefix;

/* sys/path/windows_prefix.rs, with code-unit offsets instead of WTF-8 byte offsets. */
static CodexWinPrefix cpw_parse_prefix(const uint16_t *path, size_t len) {
    CodexWinPrefix result = {0};
    if (len >= 2 && cpw_sep(path[0]) && cpw_sep(path[1])) {
        if (cpw_starts(path, len, "\\\\?\\")) {
            result.verbatim = 1;
            if (len >= 8 && path[4] == 'U' && path[5] == 'N' && path[6] == 'C' && cpw_sep(path[7])) {
                size_t server_end = cpw_component_end(path, len, 8, 1);
                size_t share_start = server_end < len ? server_end + 1 : len;
                size_t share_end = cpw_component_end(path, len, share_start, 1);
                result.len = server_end + (share_end > share_start ? 1 + share_end - share_start : 0);
            } else if (len >= 6 && cpw_ascii_alpha(path[4]) && path[5] == ':' &&
                       (len == 6 || cpw_sep(path[6]))) {
                result.len = 6;
            } else {
                result.len = cpw_component_end(path, len, 4, 1);
            }
        } else if (len >= 4 && path[2] == '.' && cpw_sep(path[3])) {
            result.len = cpw_component_end(path, len, 4, 0);
        } else {
            size_t server_end = cpw_component_end(path, len, 2, 0);
            size_t share_start = server_end < len ? server_end + 1 : len;
            size_t share_end = cpw_component_end(path, len, share_start, 0);
            if (server_end > 2 && share_end > share_start) result.len = share_end;
        }
    } else if (len >= 2 && cpw_ascii_alpha(path[0]) && path[1] == ':') {
        result.len = 2;
        result.disk = 1;
    }
    return result;
}

typedef struct {
    const uint16_t *data;
    size_t len;
    int normal;
} CodexWinComponent;

/*
 * PathBuf::_push for the filename-only right-hand operand used by resolve_exe.
 * Prefix-bearing filenames replace the left side; verbatim paths rebuild
 * components, discard the appended CurDir, and pop a Normal for ParentDir.
 */
static CodexWinBuf cpw_push_filename(const CodexWinBuf *base, const CodexWinBuf *filename) {
    CodexWinBuf result = {0};
    CodexWinPrefix right = cpw_parse_prefix(filename->data, filename->len);
    if (right.len) {
        cpw_extend(&result, filename->data, filename->len);
        return result;
    }
    CodexWinPrefix prefix = cpw_parse_prefix(base->data, base->len);
    if (prefix.verbatim && filename->len) {
        if (base->len > SIZE_MAX / sizeof(CodexWinComponent) - 1) abort();
        CodexWinComponent *components = malloc((base->len + 1) * sizeof(*components));
        if (!components) abort();
        size_t count = 0;
        size_t offset = prefix.len;
        int root = offset < base->len && cpw_sep(base->data[offset]);
        if (root) ++offset;
        while (offset < base->len) {
            size_t end = cpw_component_end(base->data, base->len, offset, 1);
            size_t n = end - offset;
            if (n) {
                int dot = n == 1 && base->data[offset] == '.';
                int parent = n == 2 && base->data[offset] == '.' && base->data[offset + 1] == '.';
                components[count++] = (CodexWinComponent){base->data + offset, n, !dot && !parent};
            }
            offset = end < base->len ? end + 1 : end;
        }
        int dot = filename->len == 1 && filename->data[0] == '.';
        int parent = filename->len == 2 && filename->data[0] == '.' && filename->data[1] == '.';
        if (parent) {
            if (count && components[count - 1].normal) --count;
        } else if (!dot) {
            components[count++] = (CodexWinComponent){filename->data, filename->len, 1};
        }
        cpw_extend(&result, base->data, prefix.len);
        int need_sep = !prefix.disk && prefix.len > 0;
        if (root) {
            cpw_push(&result, '\\');
            need_sep = 0;
        }
        for (size_t i = 0; i < count; ++i) {
            if (need_sep) cpw_push(&result, '\\');
            cpw_extend(&result, components[i].data, components[i].len);
            need_sep = 1;
        }
        free(components);
        return result;
    }
    cpw_extend(&result, base->data, base->len);
    int need_sep = base->len && !cpw_sep(base->data[base->len - 1]);
    if (prefix.disk && prefix.len == base->len) need_sep = 0;
    if (need_sep) cpw_push(&result, '\\');
    cpw_extend(&result, filename->data, filename->len);
    return result;
}

#ifdef _WIN32
#include <windows.h>

/*
 * Rust binds these supported Windows APIs directly. Older TinyCC WinAPI
 * headers omit their declarations; supply the same ABI, without a fallback.
 */
WINBASEAPI int WINAPI CompareStringOrdinal(LPCWCH, int, LPCWCH, int, BOOL);
#ifdef SRWLOCK_INIT
typedef SRWLOCK CodexWinSrwLock;
#else
typedef struct { void *Ptr; } CodexWinSrwLock;
WINBASEAPI void WINAPI AcquireSRWLockExclusive(CodexWinSrwLock *);
WINBASEAPI void WINAPI ReleaseSRWLockExclusive(CodexWinSrwLock *);
#endif

typedef struct { int32_t code; int tag; } CodexWinError;
static CodexWinError cpw_ok(void) { return (CodexWinError){0, 0}; }
static CodexWinError cpw_native(DWORD code) { return (CodexWinError){(int32_t)code, 0}; }
static CodexWinError cpw_typed(int tag) { return (CodexWinError){0, tag}; }
static int cpw_failed(CodexWinError error) { return error.code != 0 || error.tag != 0; }

typedef DWORD (*CodexWinFill)(const void *, uint16_t *, DWORD);
static DWORD cpw_full_path_call(const void *path, uint16_t *out, DWORD count) {
    return GetFullPathNameW((LPCWSTR)path, count, (LPWSTR)out, NULL);
}
static DWORD cpw_current_exe_call(const void *unused, uint16_t *out, DWORD count) {
    (void)unused;
    return GetModuleFileNameW(NULL, (LPWSTR)out, count);
}
static DWORD cpw_system_directory_call(const void *unused, uint16_t *out, DWORD count) {
    (void)unused;
    return GetSystemDirectoryW((LPWSTR)out, count);
}
static DWORD cpw_windows_directory_call(const void *unused, uint16_t *out, DWORD count) {
    (void)unused;
    return GetWindowsDirectoryW((LPWSTR)out, count);
}
static DWORD cpw_parent_path_call(const void *unused, uint16_t *out, DWORD count) {
    (void)unused;
    return GetEnvironmentVariableW(L"PATH", (LPWSTR)out, count);
}

/*
 * fill_utf16_buf passes a buffer to a Windows API, then retries with the
 * returned required size. Success lengths exclude NUL; required sizes include it.
 * The 512-unit initial stack buffer also works around incorrect short-path
 * size hints from GetFullPathNameW (dylni/normpath issue 5).
 */
static CodexWinError cpw_fill_utf16(CodexWinFill call, const void *context, CodexWinBuf *out) {
    uint16_t stack[512];
    CodexWinBuf heap = {0};
    size_t n = 512;
    for (;;) {
        uint16_t *buffer = stack;
        if (n > 512) {
            cpw_reserve(&heap, n);
            n = heap.cap > UINT32_MAX ? UINT32_MAX : heap.cap;
            buffer = heap.data;
        }
        /*
         * Some successful calls return an empty string. Reset last_error so
         * a zero length can be distinguished from an actual failure.
         */
        SetLastError(0);
        size_t k = call(context, buffer, (DWORD)n);
        DWORD last = GetLastError();
        if (k == 0 && last != 0) {
            cpw_free(&heap);
            return cpw_native(last);
        }
        if (k == n && last == ERROR_INSUFFICIENT_BUFFER) {
            n = n > UINT32_MAX / 2 ? UINT32_MAX : n * 2;
        } else if (k > n) {
            n = k;
        } else if (k == n) {
            /* Success excludes NUL and failure includes it; this is unreachable. */
            abort();
        } else {
            cpw_extend(out, buffer, k);
            cpw_free(&heap);
            return cpw_ok();
        }
    }
}

static int cpw_is_verbatim(const CodexWinBuf *path) {
    return cpw_starts(path->data, path->len, "\\\\?\\") ||
           cpw_starts(path->data, path->len, "\\??\\");
}

/*
 * get_long_path: normalized absolute paths can bypass legacy MAX_PATH.
 * prefer_verbatim chooses verbatim paths even when not strictly necessary.
 * Non-verbatim paths are preferable for other applications when possible.
 */
static CodexWinError cpw_get_long_path(CodexWinBuf *path, int prefer_verbatim) {
    /* Most APIs allow 260 UTF-16 units, but CreateDirectory allows only 248. */
    if (cpw_is_verbatim(path) || (path->len == 1 && path->data[0] == 0)) return cpw_ok();
    if (path->len < 248) {
        /* Avoid GetFullPathNameW for short absolute drive or UNC paths. */
        if (path->len >= 3 && path->data[0] != '\\' && path->data[0] != '/' &&
            path->data[1] == ':' && (path->data[2] == 0 || cpw_sep(path->data[2]))) return cpw_ok();
        if (path->len >= 2 && cpw_sep(path->data[0]) && cpw_sep(path->data[1])) return cpw_ok();
    }
    CodexWinBuf absolute = {0}, result = {0};
    CodexWinError error = cpw_fill_utf16(cpw_full_path_call, path->data, &absolute);
    if (cpw_failed(error)) return error;
    size_t start = 0;
    if (prefer_verbatim || absolute.len + 1 >= 248) {
        /*
         * The API result is fully absolute and normalized, so prefix changes
         * are now safe: drive -> verbatim, device -> verbatim, UNC -> verbatim UNC.
         * Existing verbatim/NT prefixes and unknown forms are left alone.
         */
        if (absolute.len >= 3 && absolute.data[1] == ':' && absolute.data[2] == '\\') {
            cpw_ascii(&result, "\\\\?\\");
        } else if (cpw_starts(absolute.data, absolute.len, "\\\\.\\")) {
            start = 4;
            cpw_ascii(&result, "\\\\?\\");
        } else if (cpw_is_verbatim(&absolute)) {
        } else if (cpw_starts(absolute.data, absolute.len, "\\\\")) {
            start = 2;
            cpw_ascii(&result, "\\\\?\\UNC\\");
        }
    }
    cpw_extend(&result, absolute.data + start, absolute.len - start);
    cpw_push(&result, 0);
    cpw_free(&absolute);
    cpw_free(path);
    *path = result;
    return cpw_ok();
}

/* Try to return a non-verbatim path: cmd.exe does not support verbatim paths. */
static CodexWinError cpw_to_user_path(CodexWinBuf *path) {
    /* Paths over 260 units cannot have their verbatim prefix removed. */
    if (path->len > 260) return cpw_ok();
    size_t start = 0;
    int unc = 0;
    if (path->len >= 7 && cpw_starts(path->data, path->len, "\\\\?\\") &&
        path->data[5] == ':' && path->data[6] == '\\') {
        start = 4;
    } else if (cpw_starts(path->data, path->len, "\\\\?\\UNC\\")) {
        /* Turn the C of UNC into '\' so the slice starts with a UNC prefix. */
        path->data[6] = '\\';
        start = 6;
        unc = 1;
    } else {
        return cpw_get_long_path(path, 0);
    }
    CodexWinBuf full = {0};
    CodexWinError error = cpw_fill_utf16(cpw_full_path_call, path->data + start, &full);
    if (cpw_failed(error)) {
        if (unc) path->data[6] = 'C';
        return error;
    }
    size_t original_len = path->len - start - 1;
    if (full.len == original_len &&
        (!full.len || memcmp(full.data, path->data + start, full.len * sizeof(uint16_t)) == 0)) {
        cpw_push(&full, 0);
        cpw_free(path);
        *path = full;
    } else {
        if (unc) path->data[6] = 'C';
        cpw_free(&full);
    }
    return cpw_ok();
}

/* Checks existence without following symlinks; even broken executable links resolve. */
static int cpw_program_exists(CodexWinBuf *path) {
    for (size_t i = 0; i < path->len; ++i) if (path->data[i] == 0) return 0;
    cpw_push(path, 0);
    CodexWinError error = cpw_to_user_path(path);
    if (cpw_failed(error)) return 0; /* Source .ok()? discards conversion errors. */
    return GetFileAttributesW((LPCWSTR)path->data) != INVALID_FILE_ATTRIBUTES;
}

static int cpw_search_candidate(const CodexWinBuf *directory, const CodexWinBuf *filename,
                                int has_extension, CodexWinBuf *found) {
    CodexWinBuf path = cpw_push_filename(directory, filename);
    if (!has_extension) {
        CodexWinPrefix prefix = cpw_parse_prefix(path.data, path.len);
        /* set_extension returns false for a bare drive prefix without a filename. */
        if (path.len > prefix.len) cpw_ascii(&path, ".exe");
    }
    if (cpw_program_exists(&path)) {
        *found = path;
        return 1;
    }
    cpw_free(&path);
    return 0;
}

/*
 * Windows PATH is semicolon-separated. Quotes introduce literal semicolons
 * and can appear anywhere: c:\foo;c:\som"e;di"r;c:\bar contains three paths.
 * Quotes cannot themselves occur in Windows filenames, so there is no quote
 * escape. This is based on source testing; no clear grammar reference exists.
 */
static int cpw_search_path_list(const CodexWinBuf *paths, const CodexWinBuf *filename,
                                int has_extension, CodexWinBuf *found) {
    size_t index = 0;
    int must_yield = 1;
    while (must_yield || index < paths->len) {
        int required = must_yield;
        must_yield = 0;
        int quoted = 0;
        CodexWinBuf directory = {0};
        while (index < paths->len) {
            uint16_t ch = paths->data[index++];
            if (ch == '"') quoted = !quoted;
            else if (ch == ';' && !quoted) { must_yield = 1; break; }
            else cpw_push(&directory, ch);
        }
        if (!required && directory.len == 0) { cpw_free(&directory); break; }
        /* search_paths explicitly filters empty paths. */
        int exists = directory.len && cpw_search_candidate(&directory, filename, has_extension, found);
        cpw_free(&directory);
        if (exists) return 1;
    }
    return 0;
}

static int32_t codex_process_windows_env_compare(const char *left, size_t left_len,
        const char *right, size_t right_len, int *ordering) {
    CodexWinBuf a = cpw_encode_wide(left, left_len);
    CodexWinBuf b = cpw_encode_wide(right, right_len);
    /*
     * Windows applies its own language-independent, version-dependent uppercase
     * mapping to individual UTF-16 units, then compares ordinally. Surrogates
     * remain unchanged. Keep original key case and ask the OS to compare.
     */
    const uint16_t empty = 0;
    int result = CompareStringOrdinal((LPCWCH)(a.data ? a.data : &empty), (int)a.len,
        (LPCWCH)(b.data ? b.data : &empty), (int)b.len, TRUE);
    DWORD error = result == 0 ? GetLastError() : 0;
    cpw_free(&a);
    cpw_free(&b);
    if (result == 0) return (int32_t)error;
    *ordering = result == CSTR_LESS_THAN ? -1 : result == CSTR_GREATER_THAN ? 1 : 0;
    return 0;
}

/*
 * Resolve an executable name. A path is used directly; a lone filename is
 * searched. Windows strongly conventionally uses .exe, which Rust often
 * omits, so append it first. Full paths fall back to the original filename;
 * searched filenames with an existing extension are used as written.
 */
static CodexWinError cpw_resolve_exe_paths(const char *executable, size_t executable_len,
        const char *child_path, size_t child_path_len, int search_parent_paths,
        CodexWinBuf *program) {
    /* Early return when there is no filename. Verbatim paths only use '\'. */
    int verbatim = executable_len >= 4 && memcmp(executable, "\\\\?\\", 4) == 0;
    if (executable_len == 0 ||
        executable[executable_len - 1] == '\\' ||
        (!verbatim && executable[executable_len - 1] == '/')) return cpw_typed(1);
    int has_exe = executable_len >= 4 &&
        executable[executable_len - 4] == '.' &&
        (executable[executable_len - 3] == 'e' || executable[executable_len - 3] == 'E') &&
        (executable[executable_len - 2] == 'x' || executable[executable_len - 2] == 'X') &&
        (executable[executable_len - 1] == 'e' || executable[executable_len - 1] == 'E');
    int filename_only = memchr(executable, '/', executable_len) == NULL &&
                        memchr(executable, '\\', executable_len) == NULL;
    if (!filename_only) {
        /* Full paths do not search PATH. to_u16s has a distinct NUL diagnostic. */
        if (cpw_has_nul(executable, executable_len)) return cpw_typed(6);
        CodexWinBuf path = cpw_encode_wide(executable, executable_len);
        if (has_exe) {
            /* CreateProcessW decides whether an explicit .exe path exists. */
            cpw_push(&path, 0);
            CodexWinError error = cpw_to_user_path(&path);
            if (cpw_failed(error)) { cpw_free(&path); return error; }
            *program = path;
            return cpw_ok();
        }
        cpw_ascii(&path, ".exe");
        if (cpw_program_exists(&path)) {
            *program = path;
            return cpw_ok();
        }
        /*
         * The source removes only the extension it just appended. Rebuild the
         * original borrowed path because program_exists may have normalized it.
         */
        cpw_free(&path);
        path = cpw_encode_wide(executable, executable_len);
        cpw_push(&path, 0);
        CodexWinError error = cpw_to_user_path(&path);
        if (cpw_failed(error)) { cpw_free(&path); return error; }
        *program = path;
        return cpw_ok();
    }
    if (cpw_has_nul(executable, executable_len)) return cpw_typed(5);
    CodexWinBuf filename = cpw_encode_wide(executable, executable_len);
    /* CreateProcess appends .exe only when the searched name has no extension. */
    int has_extension = memchr(executable, '.', executable_len) != NULL;
    int found = 0;
    if (child_path) {
        /* 1. Child PATH, retained for consistency with Rust's historic behavior. */
        CodexWinBuf paths = cpw_encode_wide(child_path, child_path_len);
        found = cpw_search_path_list(&paths, &filename, has_extension, program);
        cpw_free(&paths);
    }
    if (!found) {
        /* 2. The application's directory. */
        CodexWinBuf app = {0};
        CodexWinError error = cpw_fill_utf16(cpw_current_exe_call, NULL, &app);
        if (!cpw_failed(error)) {
            CodexWinPrefix prefix = cpw_parse_prefix(app.data, app.len);
            size_t root_len = prefix.len;
            if (root_len < app.len && cpw_sep(app.data[root_len])) ++root_len;
            size_t end = app.len;
            while (end > root_len &&
                   !(prefix.verbatim ? app.data[end - 1] == '\\' : cpw_sep(app.data[end - 1]))) --end;
            while (end > root_len &&
                   (prefix.verbatim ? app.data[end - 1] == '\\' : cpw_sep(app.data[end - 1]))) --end;
            app.len = end;
            found = cpw_search_candidate(&app, &filename, has_extension, program);
        }
        cpw_free(&app);
    }
    if (!found) {
        /* 3. System directory. */
        CodexWinBuf directory = {0};
        CodexWinError error = cpw_fill_utf16(cpw_system_directory_call, NULL, &directory);
        if (!cpw_failed(error)) found = cpw_search_candidate(&directory, &filename, has_extension, program);
        cpw_free(&directory);
    }
    if (!found) {
        /* 4. Windows directory (the supported desktop Windows target, not UWP). */
        CodexWinBuf directory = {0};
        CodexWinError error = cpw_fill_utf16(cpw_windows_directory_call, NULL, &directory);
        if (!cpw_failed(error)) found = cpw_search_candidate(&directory, &filename, has_extension, program);
        cpw_free(&directory);
    }
    if (!found && search_parent_paths) {
        /* 5. Parent PATH is read only after all earlier search locations fail. */
        CodexWinBuf paths = {0};
        CodexWinError error = cpw_fill_utf16(cpw_parent_path_call, NULL, &paths);
        if (!cpw_failed(error)) found = cpw_search_path_list(&paths, &filename, has_extension, program);
        cpw_free(&paths);
    }
    cpw_free(&filename);
    return found ? cpw_ok() : cpw_typed(2);
}

/* Command::spawn's child PATH selection precedes resolve_exe's validation. */
static CodexWinError cpw_resolve_exe(const char *executable, size_t executable_len,
        char **envp, const size_t *envp_lens, const size_t *envp_key_lens,
        int path_changed, CodexWinBuf *program) {
    const char *child_path = NULL;
    size_t child_path_len = 0;
    if (path_changed && envp) {
        for (size_t i = 0; envp[i]; ++i) {
            int order = 0;
            int32_t code = codex_process_windows_env_compare(
                envp[i], envp_key_lens[i], "PATH", 4, &order);
            if (code != 0) return cpw_native((DWORD)code);
            if (order == 0) {
                child_path = envp[i] + envp_key_lens[i] + 1;
                child_path_len = envp_lens[i] - envp_key_lens[i] - 1;
                break;
            }
        }
    }
    return cpw_resolve_exe_paths(executable, executable_len, child_path,
        child_path_len, 1, program);
}

static int cpw_has_batch_extension(const uint16_t *path, size_t len) {
    if (len < 4 || path[len - 4] != '.') return 0;
    uint16_t a = path[len - 3], b = path[len - 2], c = path[len - 1];
    return ((a == 'b' || a == 'B') && (b == 'a' || b == 'A') && (c == 't' || c == 'T')) ||
           ((a == 'c' || a == 'C') && (b == 'm' || b == 'M') && (c == 'd' || c == 'D'));
}

/*
 * Environment blocks concatenate NUL-terminated key=value sequences and end
 * with a further NUL. An explicitly empty environment therefore has two NULs.
 * envp == NULL is distinct and inherits the unchanged parent environment.
 */
static CodexWinError cpw_make_envp(char **envp, const size_t *lengths,
                                  const size_t *key_lengths, CodexWinBuf *block) {
    if (!envp) return cpw_ok();
    if (!envp[0]) cpw_push(block, 0);
    for (size_t i = 0; envp[i]; ++i) {
        size_t key_len = key_lengths[i];
        size_t value_len = lengths[i] - key_len - 1;
        if (cpw_has_nul(envp[i], key_len)) return cpw_typed(5);
        CodexWinBuf key = cpw_encode_wide(envp[i], key_len);
        cpw_extend(block, key.data, key.len);
        cpw_free(&key);
        cpw_push(block, '=');
        const char *value = envp[i] + key_len + 1;
        if (cpw_has_nul(value, value_len)) return cpw_typed(5);
        CodexWinBuf wide = cpw_encode_wide(value, value_len);
        cpw_extend(block, wide.data, wide.len);
        cpw_free(&wide);
        cpw_push(block, 0);
    }
    cpw_push(block, 0);
    return cpw_ok();
}

/* NT layouts and direct ntdll imports mirror std/sys/pal/windows/c.rs. */
typedef struct {
    USHORT length;
    USHORT maximum_length;
    WCHAR *buffer;
} CodexNtUnicode;
typedef struct {
    union { LONG status; void *pointer; } value;
    ULONG_PTR information;
} CodexNtIoStatus;
typedef struct {
    ULONG length;
    HANDLE root_directory;
    const CodexNtUnicode *object_name;
    ULONG attributes;
    const void *security_descriptor;
    const void *security_quality_of_service;
} CodexNtObjectAttributes;
typedef void (NTAPI *CodexNtApc)(void *, CodexNtIoStatus *, ULONG);
__declspec(dllimport) LONG NTAPI NtOpenFile(HANDLE *, ULONG,
    const CodexNtObjectAttributes *, CodexNtIoStatus *, ULONG, ULONG);
__declspec(dllimport) LONG NTAPI NtCreateNamedPipeFile(HANDLE *, ULONG,
    const CodexNtObjectAttributes *, CodexNtIoStatus *, ULONG, ULONG, ULONG,
    ULONG, ULONG, ULONG, ULONG, ULONG, ULONG, const uint64_t *);
__declspec(dllimport) LONG NTAPI NtReadFile(HANDLE, HANDLE, CodexNtApc,
    const void *, CodexNtIoStatus *, void *, ULONG, const int64_t *, const ULONG *);
__declspec(dllimport) ULONG NTAPI RtlNtStatusToDosError(LONG);

static void cpw_close(HANDLE handle) {
    if (handle && handle != INVALID_HANDLE_VALUE) CloseHandle(handle);
}

/*
 * Create an anonymous pipe suitable for communicating with a child process.
 * CreatePipe's synchronous handles cannot support the asynchronous reads
 * required by read_output. NtCreateNamedPipeFile gives us one asynchronous
 * handle (ours) and a synchronous inheritable console-compatible handle (theirs).
 *
 * ours_readable selects which side reads. Ours is always overlapped and may
 * only have one operation in flight.
 * FIXME(joboet) from the source: shared Read/Sync uses elsewhere need not
 * guarantee that; forwarding inner-handle operations could abort concurrently.
 */
static CodexWinError cpw_child_pipe(int ours_readable, int inheritable,
                                   HANDLE *ours_out, HANDLE *theirs_out) {
    /* 64 KiB matches a typical Linux pipe capacity. */
    const ULONG capacity = 64 * 1024;
    CodexNtIoStatus io_status = {0};
    CodexNtObjectAttributes attributes = {0};
    attributes.length = sizeof(attributes);
    HANDLE filesystem = NULL, ours = NULL, theirs = NULL;
    WCHAR filesystem_path[] = L"\\??\\PIPE\\";
    CodexNtUnicode name = {
        (USHORT)(sizeof(filesystem_path) - sizeof(WCHAR)),
        (USHORT)(sizeof(filesystem_path) - sizeof(WCHAR)), filesystem_path
    };
    attributes.object_name = &name;
    LONG status = NtOpenFile(&filesystem, SYNCHRONIZE | GENERIC_READ,
        &attributes, &io_status, FILE_SHARE_READ | FILE_SHARE_WRITE, 0x20);
    if (status < 0) return cpw_native(RtlNtStatusToDosError(status));
    /*
     * Use handles instead of names from now on. The empty Buffer must be NULL,
     * rather than the address of an empty string, as mitigation for Rust #143078:
     * third-party hook DLLs may rely on the precise form even though Windows does not.
     */
    CodexNtUnicode empty = {0};
    attributes.object_name = &empty;
    attributes.root_directory = filesystem;
    /*
     * A negative relative timeout is measured in 100 ns units. 50 ms matches
     * the default chosen by CreateNamedPipeW.
     */
    const uint64_t timeout = (uint64_t)(-(int64_t)(50 * 10000));
    status = NtCreateNamedPipeFile(&ours,
        SYNCHRONIZE | (ours_readable ? GENERIC_READ : GENERIC_WRITE),
        &attributes, &io_status, ours_readable ? FILE_SHARE_WRITE : FILE_SHARE_READ,
        2 /* FILE_CREATE */, 0, 0 /* byte stream type */, 0 /* byte stream mode */,
        0 /* queue operation */, 1 /* one client */, capacity, capacity, &timeout);
    if (status < 0) {
        CodexWinError error = cpw_native(RtlNtStatusToDosError(status));
        cpw_close(filesystem);
        return error;
    }
    /* Reopen the nameless pipe through RootDirectory for synchronous access. */
    attributes.root_directory = ours;
    if (inheritable) attributes.attributes |= 2 /* OBJ_INHERIT */;
    status = NtOpenFile(&theirs, SYNCHRONIZE |
        (ours_readable ? GENERIC_WRITE | FILE_READ_ATTRIBUTES : GENERIC_READ),
        &attributes, &io_status, 0,
        0x40 /* FILE_NON_DIRECTORY_FILE */ | 0x20 /* FILE_SYNCHRONOUS_IO_NONALERT */);
    if (status < 0) {
        CodexWinError error = cpw_native(RtlNtStatusToDosError(status));
        cpw_close(ours);
        cpw_close(filesystem);
        return error;
    }
    cpw_close(filesystem);
    *ours_out = ours;
    *theirs_out = theirs;
    return cpw_ok();
}

/* Stdio::{Inherit, Null, MakePipe}; the V builder resolves source defaults. */
static CodexWinError cpw_stdio(int mode, DWORD id, HANDLE *parent, HANDLE *child) {
    *parent = NULL;
    *child = NULL;
    if (mode == 0) {
        HANDLE original = GetStdHandle(id);
        /* Missing stdio propagates a null handle rather than an error. */
        if (original == NULL || original == INVALID_HANDLE_VALUE) return cpw_ok();
        HANDLE process = GetCurrentProcess();
        if (!DuplicateHandle(process, original, process, child, 0, TRUE, DUPLICATE_SAME_ACCESS))
            return cpw_native(GetLastError());
        /* Do not close the original borrowed standard handle. */
        return cpw_ok();
    }
    if (mode == 2) return cpw_child_pipe(id != STD_INPUT_HANDLE, 1, parent, child);
    /*
     * Open NUL with the appropriate read/write permissions and inheritable
     * handle, using OpenOptions' source default share flags and attributes.
     */
    SECURITY_ATTRIBUTES attributes = {sizeof(attributes), NULL, TRUE};
    HANDLE handle = CreateFileW(L"\\\\.\\NUL",
        id == STD_INPUT_HANDLE ? GENERIC_READ : GENERIC_WRITE,
        FILE_SHARE_READ | FILE_SHARE_WRITE | FILE_SHARE_DELETE,
        &attributes, OPEN_EXISTING, 0, NULL);
    if (handle == INVALID_HANDLE_VALUE) return cpw_native(GetLastError());
    *child = handle;
    return cpw_ok();
}

typedef struct { unsigned char *data; size_t len; size_t cap; } CodexWinBytes;
static int cpw_bytes_try_reserve(CodexWinBytes *buf, size_t additional) {
    if (additional > SIZE_MAX - buf->len) return 0;
    size_t required = buf->len + additional;
    if (required <= buf->cap) return 1;
    /* RawVec's existing capacity is bounded by isize::MAX, so this cannot wrap. */
    size_t capacity = buf->cap * 2;
    if (capacity < required) capacity = required;
    if (capacity < 8) capacity = 8;
    if (capacity > PTRDIFF_MAX) return 0;
    void *data = realloc(buf->data, capacity);
    if (!data) return 0;
    buf->data = data;
    buf->cap = capacity;
    return 1;
}
static void cpw_bytes_reserve(CodexWinBytes *buf, size_t additional) {
    if (!cpw_bytes_try_reserve(buf, additional)) abort();
}

/*
 * Handle::synchronous_read uses NtReadFile and, for asynchronous handles, waits
 * until the IO_STATUS_BLOCK completes. Returning while pending would expose
 * stack/buffer memory to later writes, so the source aborts in that case.
 */
static CodexWinError cpw_sync_read(HANDLE pipe, unsigned char *buffer, size_t len, size_t *read) {
    CodexNtIoStatus status_block = {0};
    status_block.value.status = 0x103 /* STATUS_PENDING */;
    ULONG count = len > UINT32_MAX ? UINT32_MAX : (ULONG)len;
    LONG status = NtReadFile(pipe, NULL, NULL, NULL, &status_block, buffer, count, NULL, NULL);
    if (status == 0x103) {
        WaitForSingleObject(pipe, INFINITE);
        status = status_block.value.status;
    }
    if (status == 0x103) {
        fputs("I/O error: operation failed to complete synchronously\n", stderr);
        abort();
    }
    if (status == (LONG)0xc0000011u /* STATUS_END_OF_FILE */) {
        *read = 0;
        return cpw_ok();
    }
    if (status >= 0) {
        *read = (size_t)status_block.information;
        return cpw_ok();
    }
    DWORD error = RtlNtStatusToDosError(status);
    /* Handle::Read treats every BrokenPipe kind as EOF, including ERROR_NO_DATA. */
    if (error == ERROR_BROKEN_PIPE || error == ERROR_NO_DATA) {
        *read = 0;
        return cpw_ok();
    }
    return cpw_native(error);
}

static CodexWinError cpw_probe_read(HANDLE pipe, CodexWinBytes *dst, size_t *read) {
    unsigned char probe[32] = {0};
    CodexWinError error = cpw_sync_read(pipe, probe, sizeof(probe), read);
    if (cpw_failed(error)) return error;
    /* Allocation cannot fail recoverably after these bytes have been consumed. */
    cpw_bytes_reserve(dst, *read);
    if (*read) memcpy(dst->data + dst->len, probe, *read);
    dst->len += *read;
    return cpw_ok();
}

/* default_read_to_end, specialized to Handle::Read and no size hint. */
static CodexWinError cpw_read_to_end(HANDLE pipe, CodexWinBytes *dst) {
    size_t start_cap = dst->cap;
    size_t max_read_size = 8192; /* DEFAULT_BUF_SIZE */
    size_t read = 0;
    CodexWinError error;
    /* Avoid inflating empty/small vectors until data is known to exist. */
    if (dst->cap - dst->len < 32) {
        error = cpw_probe_read(pipe, dst, &read);
        if (cpw_failed(error) || read == 0) return error;
    }
    size_t short_reads = 0;
    for (;;) {
        if (dst->len == dst->cap && dst->cap == start_cap) {
            /* Probe an exact fit before unnecessarily doubling capacity. */
            error = cpw_probe_read(pipe, dst, &read);
            if (cpw_failed(error) || read == 0) return error;
        }
        if (dst->len == dst->cap && !cpw_bytes_try_reserve(dst, 32)) return cpw_typed(7);
        size_t len = dst->cap - dst->len;
        if (len > max_read_size) len = max_read_size;
        error = cpw_sync_read(pipe, dst->data + dst->len, len, &read);
        if (cpw_failed(error)) return error;
        dst->len += read;
        if (read == 0) return cpw_ok();
        if (read < len) ++short_reads;
        else short_reads = 0;
        /*
         * Handle::read_buf initializes exactly the bytes it fills, so no
         * initialized-but-unfilled bytes carry to the next iteration.
         * After two short reads, initialization costs no longer require a cap.
         */
        if (read < len && short_reads > 1) max_read_size = SIZE_MAX;
        /* A full read using the current maximum permits a larger next read. */
        if (len >= max_read_size && read == len)
            max_read_size = max_read_size > SIZE_MAX / 2 ? SIZE_MAX : max_read_size * 2;
    }
}

typedef enum { CPW_NOT_READING, CPW_READING, CPW_READ } CodexWinReadState;
typedef struct {
    HANDLE pipe;
    HANDLE event;
    OVERLAPPED *overlapped; /* A heap allocation keeps its address stable. */
    CodexWinBytes *dst;
    CodexWinReadState state;
    size_t read;
} CodexWinAsyncPipe;

static CodexWinError cpw_async_new(CodexWinAsyncPipe *pipe, HANDLE handle, CodexWinBytes *dst) {
    memset(pipe, 0, sizeof(*pipe));
    pipe->pipe = handle;
    pipe->dst = dst;
    /*
     * A manual-reset event starts signaled, naturally allowing the first
     * WaitForMultipleObjects to fall through. Scheduling I/O resets it.
     */
    pipe->event = CreateEventW(NULL, TRUE, TRUE, NULL);
    if (!pipe->event) return cpw_native(GetLastError());
    pipe->overlapped = calloc(1, sizeof(*pipe->overlapped));
    if (!pipe->overlapped) abort();
    pipe->overlapped->hEvent = pipe->event;
    return cpw_ok();
}

/*
 * Schedule an overlapped read while not already reading.
 * If EOF is returned, result must not be called or it could block forever.
 */
static CodexWinError cpw_async_schedule(CodexWinAsyncPipe *pipe, int *more) {
    if (pipe->state != CPW_NOT_READING) abort();
    if (pipe->dst->cap == pipe->dst->len)
        cpw_bytes_reserve(pipe->dst, pipe->dst->cap == 0 ? 16 : 1);
    size_t available = pipe->dst->cap - pipe->dst->len;
    DWORD count = available > UINT32_MAX ? UINT32_MAX : (DWORD)available;
    DWORD read = 0;
    BOOL success = ReadFile(pipe->pipe, pipe->dst->data + pipe->dst->len,
                           count, &read, pipe->overlapped);
    if (!success) {
        DWORD error = GetLastError();
        if (error == ERROR_IO_PENDING) {
            pipe->state = CPW_READING;
            *more = 1;
            return cpw_ok();
        }
        if (error == ERROR_BROKEN_PIPE) read = 0;
        else return cpw_native(error);
    }
    if (read == 0) {
        *more = 0;
        return cpw_ok();
    }
    /*
     * Immediate completion leaves the event signaled. Otherwise the pending
     * operation reset the event and the state above was set to Reading.
     */
    pipe->state = CPW_READ;
    pipe->read = read;
    *more = 1;
    return cpw_ok();
}

/*
 * Complete a pending read. true means data remains; false means EOF.
 * The source comment mentions a wait argument; result always waits.
 */
static CodexWinError cpw_async_result(CodexWinAsyncPipe *pipe, int *more) {
    if (pipe->state == CPW_NOT_READING) { *more = 1; return cpw_ok(); }
    size_t count = pipe->read;
    if (pipe->state == CPW_READING) {
        DWORD read = 0;
        if (!GetOverlappedResult(pipe->pipe, pipe->overlapped, &read, TRUE)) {
            DWORD error = GetLastError();
            if (error == ERROR_HANDLE_EOF || error == ERROR_BROKEN_PIPE) read = 0;
            else return cpw_native(error);
        }
        count = read;
    }
    pipe->state = CPW_NOT_READING;
    pipe->dst->len += count;
    *more = count != 0;
    return cpw_ok();
}

/* Finish the remaining scheduled and subsequent reads from one pipe. */
static CodexWinError cpw_async_finish(CodexWinAsyncPipe *pipe) {
    for (;;) {
        int more;
        CodexWinError error = cpw_async_result(pipe, &more);
        if (cpw_failed(error) || !more) return error;
        error = cpw_async_schedule(pipe, &more);
        if (cpw_failed(error) || !more) return error;
    }
}

static void cpw_async_drop(CodexWinAsyncPipe *pipe) {
    if (pipe->state == CPW_READING) {
        /*
         * The OS requires both OVERLAPPED and buffer pointers to remain valid
         * throughout I/O. Cancel then complete the read before freeing them.
         * If either step fails, leak them for memory safety, taking the buffer
         * out of the caller's vector so it cannot be copied/freed prematurely.
         */
        int more;
        if (!CancelIo(pipe->pipe) || cpw_failed(cpw_async_result(pipe, &more))) {
            pipe->dst->data = NULL;
            pipe->dst->len = pipe->dst->cap = 0;
            pipe->overlapped = NULL;
        }
    }
    cpw_close(pipe->pipe);
    cpw_close(pipe->event);
    free(pipe->overlapped);
    memset(pipe, 0, sizeof(*pipe));
}

/* Drain stdout and stderr together, without sequential-pipe deadlock. */
static CodexWinError cpw_read_output(HANDLE first, CodexWinBytes *out,
                                     HANDLE second, CodexWinBytes *err) {
    CodexWinAsyncPipe p1 = {0}, p2 = {0};
    CodexWinError error = cpw_async_new(&p1, first, out);
    if (cpw_failed(error)) {
        cpw_async_drop(&p1);
        cpw_close(second);
        return error;
    }
    error = cpw_async_new(&p2, second, err);
    if (cpw_failed(error)) goto done;
    HANDLE events[2] = {p1.event, p2.event};
    /*
     * Wait for either scheduled operation. On EOF, finish the other pipe.
     * All pointers stay valid until completion; AsyncPipe's destructor handles
     * cancellation on every error path.
     */
    for (;;) {
        DWORD result = WaitForMultipleObjects(2, events, FALSE, INFINITE);
        CodexWinAsyncPipe *ready, *other;
        if (result == WAIT_OBJECT_0) { ready = &p1; other = &p2; }
        else if (result == WAIT_OBJECT_0 + 1) { ready = &p2; other = &p1; }
        else { error = cpw_native(GetLastError()); break; }
        int more;
        error = cpw_async_result(ready, &more);
        if (cpw_failed(error)) break;
        if (more) {
            error = cpw_async_schedule(ready, &more);
            if (cpw_failed(error)) break;
        }
        if (!more) { error = cpw_async_finish(other); break; }
    }
done:
    cpw_async_drop(&p2);
    cpw_async_drop(&p1);
    return error;
}

static int32_t codex_process_output(const char *executable, size_t executable_len,
        char **argv, const size_t *argv_lens,
        char **envp, const size_t *envp_lens, const size_t *envp_key_lens,
        int path_changed, int stdin_mode, int stdout_mode, int stderr_mode,
        unsigned char **out_bytes, size_t *out_len,
        unsigned char **err_bytes, size_t *err_len,
        int32_t *status, int *capture_failed, int *error_tag) {
    *out_bytes = NULL; *out_len = 0;
    *err_bytes = NULL; *err_len = 0;
    *status = 0; *capture_failed = 0; *error_tag = 0;
    CodexWinBuf program = {0}, command = {0}, environment = {0};
    CodexWinBytes out = {0}, err = {0};
    HANDLE parents[3] = {NULL, NULL, NULL};
    HANDLE children[3] = {NULL, NULL, NULL};
    PROCESS_INFORMATION process = {0};
    CodexWinError error = cpw_resolve_exe(executable, executable_len,
        envp, envp_lens, envp_key_lens, path_changed, &program);
    if (cpw_failed(error)) goto done;

    int batch;
    if (cpw_is_verbatim(&program)) {
        batch = cpw_has_batch_extension(program.data, program.len - 1);
    } else {
        /* Resolve the final filename before detecting .bat or .cmd. */
        CodexWinBuf full = {0};
        error = cpw_fill_utf16(cpw_full_path_call, program.data, &full);
        if (cpw_failed(error)) goto done;
        batch = cpw_has_batch_extension(full.data, full.len);
        cpw_free(&full);
    }
    if (batch) {
        /* Use the system command prompt, not COMSPEC or a PATH lookup. */
        CodexWinBuf prompt = {0};
        error = cpw_fill_utf16(cpw_system_directory_call, NULL, &prompt);
        if (cpw_failed(error)) goto done;
        cpw_ascii(&prompt, "\\cmd.exe");
        cpw_push(&prompt, 0);
        int tag = cpw_make_bat_command_line(program.data, program.len,
            argv, argv_lens, NULL, 0, &command);
        if (tag) {
            cpw_free(&prompt);
            error = cpw_typed(tag);
            goto done;
        }
        cpw_free(&program);
        program = prompt;
    } else {
        int tag = cpw_make_command_line(executable, executable_len,
            argv, argv_lens, NULL, 0, &command);
        if (tag) { error = cpw_typed(tag); goto done; }
    }
    cpw_push(&command, 0); /* Add null terminator. */

    /* The source uses CREATE_UNICODE_ENVIRONMENT (borrowed from libuv). */
    error = cpw_make_envp(envp, envp_lens, envp_key_lens, &environment);
    if (cpw_failed(error)) goto done;

    /*
     * Preparing inheritable stdio handles duplicates existing handles. Any
     * concurrent child could inherit them, so guard the whole remaining spawn
     * with the same SRW mutex primitive used by Rust.
     * See the source reference: https://support.microsoft.com/kb/315939
     */
    static CodexWinSrwLock create_process_lock = {0};
    AcquireSRWLockExclusive(&create_process_lock);
    int modes[3] = {stdin_mode, stdout_mode, stderr_mode};
    DWORD ids[3] = {STD_INPUT_HANDLE, STD_OUTPUT_HANDLE, STD_ERROR_HANDLE};
    for (size_t i = 0; i < 3; ++i) {
        error = cpw_stdio(modes[i], ids[i], &parents[i], &children[i]);
        if (cpw_failed(error)) goto spawn_done;
    }
    STARTUPINFOW startup = {0};
    startup.cb = sizeof(startup);
    /*
     * Set hStd fields if at least one handle is non-null; otherwise let Windows
     * supply defaults. This keeps Win7 and Win8+ behavior more consistent.
     */
    if (children[0] || children[1] || children[2]) {
        startup.dwFlags |= STARTF_USESTDHANDLES;
        startup.hStdInput = children[0];
        startup.hStdOutput = children[1];
        startup.hStdError = children[2];
    }
    if (!CreateProcessW((LPCWSTR)program.data, (LPWSTR)command.data,
        NULL, NULL, TRUE, CREATE_UNICODE_ENVIRONMENT,
        envp ? environment.data : NULL, NULL, &startup, &process)) {
        error = cpw_native(GetLastError());
    }
spawn_done:
    for (size_t i = 3; i > 0; --i) { cpw_close(children[i - 1]); children[i - 1] = NULL; }
    ReleaseSRWLockExclusive(&create_process_lock);
    if (cpw_failed(error)) goto done;

    /* process::output drops a configured piped stdin before collecting output. */
    cpw_close(parents[0]);
    parents[0] = NULL;
    if (parents[1] && parents[2]) {
        HANDLE first = parents[1], second = parents[2];
        parents[1] = parents[2] = NULL; /* read_output consumes both ChildPipes. */
        error = cpw_read_output(first, &out, second, &err);
    } else if (parents[1]) {
        error = cpw_read_to_end(parents[1], &out);
        cpw_close(parents[1]);
        parents[1] = NULL;
    } else if (parents[2]) {
        error = cpw_read_to_end(parents[2], &err);
        cpw_close(parents[2]);
        parents[2] = NULL;
    }
    if (cpw_failed(error)) {
        /* The source unwraps read errors, rather than returning an output error. */
        *capture_failed = 1;
        goto done;
    }

    /* Process::wait; ExitStatus stores the complete unsigned 32-bit code. */
    if (WaitForSingleObject(process.hProcess, INFINITE) != WAIT_OBJECT_0) {
        error = cpw_native(GetLastError());
        goto done;
    }
    DWORD exit_status = 0;
    if (!GetExitCodeProcess(process.hProcess, &exit_status)) {
        error = cpw_native(GetLastError());
        goto done;
    }
    *status = (int32_t)exit_status;

done:
    for (size_t i = 0; i < 3; ++i) cpw_close(parents[i]);
    cpw_close(process.hThread);
    cpw_close(process.hProcess);
    cpw_free(&program);
    cpw_free(&command);
    cpw_free(&environment);
    *out_bytes = out.data; *out_len = out.len;
    *err_bytes = err.data; *err_len = err.len;
    *error_tag = error.tag;
    return error.code;
}

#ifdef CUSTOM_DEFINE_test
/*
 * Test-private translations of the setup APIs used by the original Windows
 * process tests. They call the actual operating system and do not supply
 * synthetic handles, filesystem entries, environment values, or read results.
 */
WINBASEAPI BOOLEAN WINAPI CreateSymbolicLinkW(LPCWSTR, LPCWSTR, DWORD);
__declspec(dllimport) LONG NTAPI NtWriteFile(HANDLE, HANDLE, CodexNtApc,
    const void *, CodexNtIoStatus *, const void *, ULONG, const int64_t *, const ULONG *);

/* sys/env/windows.rs::setenv; the fixture supplies checked, terminated units. */
static int32_t cpw_fixture_set_env(const uint16_t *name, const uint16_t *value) {
    return SetEnvironmentVariableW((LPCWSTR)name, (LPCWSTR)value)
        ? 0 : (int32_t)GetLastError();
}

/* sys/fs/windows.rs::symlink_inner, with dir=false as in windows_exe_resolver. */
static CodexWinError cpw_fixture_symlink(const char *original, size_t original_len,
        const char *link, size_t link_len) {
    if (cpw_has_nul(original, original_len) || cpw_has_nul(link, link_len)) return cpw_typed(6);
    CodexWinBuf from = cpw_encode_wide(original, original_len);
    CodexWinBuf to = cpw_encode_wide(link, link_len);
    cpw_push(&from, 0);
    cpw_push(&to, 0);
    CodexWinError error = cpw_get_long_path(&to, 1);
    if (!cpw_failed(error)) {
        /*
         * Windows 10 Creators Update permits unprivileged symlinks in
         * Developer Mode when ALLOW_UNPRIVILEGED_CREATE is requested.
         * Older Windows rejects that flag, so retry without it only then.
         */
        if (!CreateSymbolicLinkW((LPCWSTR)to.data, (LPCWSTR)from.data, 2)) {
            DWORD code = GetLastError();
            if (code == ERROR_INVALID_PARAMETER) {
                if (!CreateSymbolicLinkW((LPCWSTR)to.data, (LPCWSTR)from.data, 0))
                    error = cpw_native(GetLastError());
            } else error = cpw_native(code);
        }
    }
    cpw_free(&to);
    cpw_free(&from);
    return error;
}

/* Handle::synchronous_write(None), needed to establish the fallback read fixture. */
static CodexWinError cpw_fixture_sync_write(HANDLE pipe,
        const unsigned char *buffer, size_t len, size_t *written) {
    CodexNtIoStatus status_block = {0};
    status_block.value.status = 0x103; /* STATUS_PENDING */
    ULONG count = len > UINT32_MAX ? UINT32_MAX : (ULONG)len;
    LONG status = NtWriteFile(pipe, NULL, NULL, NULL, &status_block, buffer, count, NULL, NULL);
    if (status == 0x103) {
        WaitForSingleObject(pipe, INFINITE);
        status = status_block.value.status;
    }
    /* A pending operation still owns both buffer and stack pointers. */
    if (status == 0x103) {
        fputs("I/O error: operation failed to complete synchronously\n", stderr);
        abort();
    }
    if (status >= 0) {
        *written = (size_t)status_block.information;
        return cpw_ok();
    }
    return cpw_native(RtlNtStatusToDosError(status));
}
#endif /* CUSTOM_DEFINE_test */

#endif /* _WIN32 */
#endif /* CODEX_STD_PROCESS_NATIVE_WINDOWS_H */
