#ifndef CODEX_UUID_CONTEXT_V7_NATIVE_H
#define CODEX_UUID_CONTEXT_V7_NATIVE_H

#include <stdlib.h>

/* Storage and synchronization for timestamp.rs's static Mutex<ContextV7>.
 * calloc supplies the all-zero ContextV7::new() representation. Like Rust's
 * static context, this allocation lives for the duration of the process.
 * Counter, timestamp, precision and reseeding operations are translated in V. */
static void *codex_uuid_context_v7_storage;

#ifdef _WIN32
#include <windows.h>
static SRWLOCK codex_uuid_context_v7_mutex = SRWLOCK_INIT;
static void *codex_uuid_context_v7_lock(size_t size) {
    AcquireSRWLockExclusive(&codex_uuid_context_v7_mutex);
    if (!codex_uuid_context_v7_storage) {
        codex_uuid_context_v7_storage = calloc(1, size);
    }
    return codex_uuid_context_v7_storage;
}
static void codex_uuid_context_v7_unlock(void) {
    ReleaseSRWLockExclusive(&codex_uuid_context_v7_mutex);
}
#else
#include <pthread.h>
static pthread_mutex_t codex_uuid_context_v7_mutex = PTHREAD_MUTEX_INITIALIZER;
static void *codex_uuid_context_v7_lock(size_t size) {
    pthread_mutex_lock(&codex_uuid_context_v7_mutex);
    if (!codex_uuid_context_v7_storage) {
        codex_uuid_context_v7_storage = calloc(1, size);
    }
    return codex_uuid_context_v7_storage;
}
static void codex_uuid_context_v7_unlock(void) {
    pthread_mutex_unlock(&codex_uuid_context_v7_mutex);
}
#endif

#endif
