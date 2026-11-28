// Thread-local native storage backs the Rust RefCell<Option<PathBuf>> guards.
// Buffers retain native bytes and explicit lengths, including embedded NUL bytes.
#ifndef CODEX_ABSOLUTE_PATH_GUARD_NATIVE_H
#define CODEX_ABSOLUTE_PATH_GUARD_NATIVE_H
#include <stdint.h>
#include <stdlib.h>
#include <string.h>
#ifdef _MSC_VER
#define CODEX_ABSOLUTE_PATH_TLS __declspec(thread)
#else
#define CODEX_ABSOLUTE_PATH_TLS __thread
#endif
typedef struct {
    char *bytes;
    size_t length;
} CodexAbsolutePathGuardValue;
static CODEX_ABSOLUTE_PATH_TLS CodexAbsolutePathGuardValue codex_absolute_path_base;
static CODEX_ABSOLUTE_PATH_TLS CodexAbsolutePathGuardValue codex_absolute_path_home;

static CodexAbsolutePathGuardValue *codex_absolute_path_guard_slot(int32_t home) {
    return home ? &codex_absolute_path_home : &codex_absolute_path_base;
}
static char *codex_absolute_path_guard_get(int32_t home, size_t *length) {
    CodexAbsolutePathGuardValue *slot = codex_absolute_path_guard_slot(home);
    *length = slot->length;
    return slot->bytes;
}
static void codex_absolute_path_guard_set(int32_t home, const char *bytes, size_t length) {
    CodexAbsolutePathGuardValue *slot = codex_absolute_path_guard_slot(home);
    char *replacement = NULL;
    if (bytes) {
        replacement = (char *)malloc(length + 1);
        if (!replacement) abort();
        memcpy(replacement, bytes, length);
        replacement[length] = 0;
    }
    free(slot->bytes);
    slot->bytes = replacement;
    slot->length = bytes ? length : 0;
}
#endif
