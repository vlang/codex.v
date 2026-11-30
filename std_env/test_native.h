/* Test-private instantiations of Rust sys/env/{unix,windows}.rs::setenv and
 * unsetenv at the native.h pin. The selected public surface remains read-only.
 * Environment-mutating tests run in their own V test executable, matching
 * Rust's isolated env_modify integration test. No other fixture thread reads
 * or writes the environment while these calls execute.
 */
#ifndef CODEX_STD_ENV_TEST_NATIVE_H
#define CODEX_STD_ENV_TEST_NATIVE_H
#include "native.h"
#ifdef _WIN32
static int codex_std_env_fixture_set_wide(const uint16_t *name,
        const uint16_t *value, int *error) {
    if (SetEnvironmentVariableW((const WCHAR *)name, (const WCHAR *)value)) return 1;
    *error = (int)GetLastError();
    return 0;
}
static int codex_std_env_fixture_remove_wide(const uint16_t *name, int *error) {
    if (SetEnvironmentVariableW((const WCHAR *)name, NULL)) return 1;
    *error = (int)GetLastError();
    return 0;
}
#else
static int codex_std_env_fixture_set(const char *name, const char *value, int *error) {
    codex_std_env_write_lock();
    int status = setenv(name, value, 1);
    if (status < 0) *error = errno;
    codex_std_env_write_unlock();
    return status == 0;
}
static int codex_std_env_fixture_remove(const char *name, int *error) {
    codex_std_env_write_lock();
    int status = unsetenv(name);
    if (status < 0) *error = errno;
    codex_std_env_write_unlock();
    return status == 0;
}
#endif
#endif
