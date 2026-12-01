// Selected Rust 1.95 process output implementation. Native buffers form the
// transport to V's owned byte strings; allocation failures preserve the source
// operation's infallible/try_reserve distinction. The Unix bridge passes argv
// directly to the native exec API without assembling a shell command.
#ifndef CODEX_STD_PROCESS_NATIVE_H
#define CODEX_STD_PROCESS_NATIVE_H
#include <stdint.h>
#include <stddef.h>
#include <stdlib.h>
#include <string.h>
#include <limits.h>
#include <errno.h>
#ifdef _WIN32
#include "native_windows.h"
#else
#include "native_unix.h"
#endif
// std's ExitStatus::code: Unix signals have no exit code; Windows always does.
static int codex_process_exit_code(int32_t status, int32_t *value) {
#ifdef _WIN32
    *value = status;
    return 1;
#else
    if (!WIFEXITED(status)) return 0;
    *value = WEXITSTATUS(status);
    return 1;
#endif
}
#endif
