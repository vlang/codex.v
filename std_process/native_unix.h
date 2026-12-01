// Rust 1.95 selected Command::spawn/do_exec/posix_spawn, setup_io, read_output
// and Process::wait at 59807616e1fa2540724bfbac14d7976d7e4a3860.
// Linux and macOS are the repository's supported native Unix process targets.
// The selected builder leaves uid/gid/groups/cwd/chroot/pre_exec/pgroup/setsid
// and pidfd extensions unset; their separate public APIs are not claimed here.
#ifndef CODEX_STD_PROCESS_UNIX_H
#define CODEX_STD_PROCESS_UNIX_H
#include <unistd.h>
#include <fcntl.h>
#include <poll.h>
#include <signal.h>
#include <spawn.h>
#include <sys/ioctl.h>
#include <sys/socket.h>
#include <sys/wait.h>
#include <stdio.h>
#include "../std_env/native.h"
#if defined(__GLIBC__)
#include <gnu/libc-version.h>
#endif

// RAII FileDesc/ChildPipes drops become explicit scope cleanup in this C ABI.
static void codex_process_close(int *fd) {
    if (*fd >= 0) { close(*fd); *fd = -1; }
}

static int codex_process_pipe(int fds[2]) {
#if defined(__linux__)
    // Atomically setting CLOEXEC avoids a racing exec inheriting the pipe.
    return pipe2(fds, O_CLOEXEC) < 0 ? errno : 0;
#else
    if (pipe(fds) < 0) return errno;
    for (int i = 0; i < 2; ++i) {
#if defined(__APPLE__)
        // FileDesc::set_cloexec selects ioctl(FIOCLEX) on Apple targets.
        if (ioctl(fds[i], FIOCLEX) < 0) {
#else
        int flags = fcntl(fds[i], F_GETFD);
        if (flags < 0 || fcntl(fds[i], F_SETFD, flags | FD_CLOEXEC) < 0) {
#endif
            int code = errno;
            codex_process_close(&fds[0]); codex_process_close(&fds[1]);
            return code;
        }
    }
    return 0;
#endif
}

// Stdio::to_child_stdio for Inherit, Null, and MakePipe, in source order.
static int codex_process_setup_io(int mode, int readable, int *ours, int *theirs) {
    *ours = -1; *theirs = -1;
    if (mode == 0) return 0;
    if (mode == 1) {
        do { *theirs = open("/dev/null", (readable ? O_RDONLY : O_WRONLY) | O_CLOEXEC); }
        while (*theirs < 0 && errno == EINTR);
        return *theirs < 0 ? errno : 0;
    }
    int pair[2] = {-1, -1};
    int code = codex_process_pipe(pair);
    if (code) return code;
    *ours = pair[readable ? 1 : 0];
    *theirs = pair[readable ? 0 : 1];
    return 0;
}

#if defined(__GLIBC__)
// sys/pal/unix/os.rs::parse_glibc_version takes the first two dot-separated
// usize values. Checked decimal accumulation is the source FromStr operation.
static int codex_process_version_part(const char **text, size_t *value) {
    const char *p = *text;
    if (*p == '+') ++p;
    if (*p < '0' || *p > '9') return 0;
    size_t result = 0;
    while (*p >= '0' && *p <= '9') {
        unsigned digit = (unsigned)(*p++ - '0');
        if (result > (SIZE_MAX - digit) / 10) return 0;
        result = result * 10 + digit;
    }
    if (*p && *p != '.') return 0;
    *text = p; *value = result;
    return 1;
}
#endif

static int codex_process_can_spawn(const char *program, int path_changed) {
    // posix_spawnp uses the parent's PATH. A changed PATH with a bare program
    // requires the source fork/execvp path, which installs the captured env.
    if (path_changed && !strchr(program, '/')) return 0;
#if defined(__linux__) && defined(__GLIBC__)
    // Only glibc 2.24+ can report ENOENT directly from posix_spawn.
    const char *version = gnu_get_libc_version();
    size_t major, minor;
    if (!codex_process_version_part(&version, &major) || *version++ != '.' ||
        !codex_process_version_part(&version, &minor)) return 0;
    return major > 2 || (major == 2 && minor >= 24);
#elif defined(__linux__) || defined(__APPLE__)
    return 1;
#else
    return 0;
#endif
}

static int codex_process_posix_spawn(const char *program, char **argv, char **envp,
                                    const int theirs[3], pid_t *pid) {
    posix_spawnattr_t attrs;
    posix_spawn_file_actions_t actions;
    int code = posix_spawnattr_init(&attrs);
    if (code) return code;
    code = posix_spawn_file_actions_init(&actions);
    if (code) { posix_spawnattr_destroy(&attrs); return code; }
    for (int i = 0; i < 3; ++i) {
        if (theirs[i] >= 0) {
            code = posix_spawn_file_actions_adddup2(&actions, theirs[i], i);
            if (code) goto done;
        }
    }
    // Inherit the signal mask; do not call posix_spawnattr_setsigmask.
    // Rust's default (without -Zon-broken-pipe) resets SIGPIPE to SIG_DFL.
    sigset_t defaults;
    if (sigemptyset(&defaults) < 0 || sigaddset(&defaults, SIGPIPE) < 0) {
        code = errno; goto done;
    }
    code = posix_spawnattr_setsigdefault(&attrs, &defaults);
    if (code) goto done;
    code = posix_spawnattr_setflags(&attrs, POSIX_SPAWN_SETSIGDEF);
    if (code) goto done;
    // Synchronize access to global environ, even with an explicit child env.
    codex_std_env_read_lock();
    code = posix_spawnp(pid, program, &actions, &attrs, argv,
                       envp ? envp : *codex_std_env_environ());
    codex_std_env_read_unlock();
done:
    posix_spawn_file_actions_destroy(&actions);
    posix_spawnattr_destroy(&attrs);
    return code;
}

static int codex_process_wait(pid_t pid, int32_t *status) {
    int native_status = 0;
    pid_t result;
    do { result = waitpid(pid, &native_status, 0); }
    while (result < 0 && errno == EINTR);
    if (result < 0) return errno;
    *status = (int32_t)native_status;
    return 0;
}

static int codex_process_exec(const char *program, char **argv, char **envp,
                             const int theirs[3]) {
    for (int i = 0; i < 3; ++i) {
        if (theirs[i] >= 0) {
            int result;
            do { result = dup2(theirs[i], i); } while (result < 0 && errno == EINTR);
            if (result < 0) return errno;
        }
    }
    // Inherit the signal mask; only reset the default broken-pipe disposition.
    if (signal(SIGPIPE, SIG_DFL) == SIG_ERR) return errno;
    // do_exec restores the parent's environment on failure. In this child-only
    // call the same Reset guard is expressed explicitly before reporting errno.
    char **saved = *codex_std_env_environ();
    if (envp) *codex_std_env_environ() = envp;
    execvp(program, argv);
    int code = errno;
    if (envp) *codex_std_env_environ() = saved;
    return code;
}

static int codex_process_fork(const char *program, char **argv, char **envp,
                             const int theirs[3], pid_t *pid) {
    int channel[2] = {-1, -1};
#if defined(__linux__)
    if (socketpair(AF_UNIX, SOCK_SEQPACKET | SOCK_CLOEXEC, 0, channel) < 0) return errno;
#else
    int pipe_error = codex_process_pipe(channel);
    if (pipe_error) return pipe_error;
#endif
    // Fork may touch PATH/environ. The parent releases the guard immediately;
    // the child deliberately leaks it: unlocking is not async-signal-safe.
    codex_std_env_read_lock();
    *pid = fork();
    if (*pid < 0) {
        int code = errno;
        codex_std_env_read_unlock();
        codex_process_close(&channel[0]); codex_process_close(&channel[1]);
        return code;
    }
    if (*pid == 0) {
        close(channel[0]);
        uint32_t code = (uint32_t)codex_process_exec(program, argv, envp, theirs);
        unsigned char message[8] = {
            (unsigned char)(code >> 24), (unsigned char)(code >> 16),
            (unsigned char)(code >> 8), (unsigned char)code, 'N', 'O', 'E', 'X'
        };
        // Pipe writes below PIPE_BUF are atomic. Never run at_exit destructors.
        if (write(channel[1], message, sizeof(message)) < 0) abort();
        _exit(1);
    }
    codex_std_env_read_unlock();
    codex_process_close(&channel[1]);
    unsigned char message[8] = {0};
    ssize_t count;
    do {
#if defined(__linux__)
        // Linux's CLOEXEC channel is a Socket; Socket::read uses recv(flags=0).
        count = recv(channel[0], message, sizeof(message), 0);
#else
        count = read(channel[0], message, sizeof(message));
#endif
    }
    while (count < 0 && errno == EINTR);
    int read_error = errno;
    codex_process_close(&channel[0]);
    if (count == 0) return 0;
    int32_t ignored_status;
    if (count == 8) {
        if (memcmp(message + 4, "NOEX", 4) != 0) {
            fputs("Validation on the CLOEXEC pipe failed\n", stderr); abort();
        }
        uint32_t code = ((uint32_t)message[0] << 24) | ((uint32_t)message[1] << 16)
                      | ((uint32_t)message[2] << 8) | message[3];
        if (codex_process_wait(*pid, &ignored_status)) {
            fputs("wait() should either return Ok or panic\n", stderr); abort();
        }
        return (int32_t)code;
    }
    // The source waits before panicking on read/short-message failures.
    if (codex_process_wait(*pid, &ignored_status)) {
        fputs("wait() should either return Ok or panic\n", stderr); abort();
    }
    if (count < 0) fprintf(stderr, "the CLOEXEC pipe failed: %d\n", read_error);
    else fputs("short read on the CLOEXEC pipe\n", stderr);
    abort();
}

// RawVec::grow_amortized for u8: max(2*capacity, required, MIN_NON_ZERO_CAP).
// One extra transport byte holds the V string terminator without changing the
// source's usable Vec capacity or the sizes passed to read/read_buf.
static int codex_process_reserve(unsigned char **bytes, size_t length,
                                 size_t *capacity, size_t additional) {
    if (additional > (size_t)PTRDIFF_MAX - length) return -1;
    size_t required = length + additional;
    if (required > *capacity) {
        // capacity <= isize::MAX, so doubling cannot overflow usize. Rust's
        // finish_grow rejects an oversized doubled capacity; it does not
        // saturate to isize::MAX and try a different allocation.
        size_t grown = *capacity * 2;
        if (grown < required) grown = required;
        if (grown < 8) grown = 8;
        if (grown > (size_t)PTRDIFF_MAX) return -1;
        unsigned char *next = (unsigned char *)realloc(*bytes, grown + 1);
        if (!next) return -1;
        *bytes = next; *capacity = grown;
    }
    return 0;
}

static int codex_process_nonblocking(int fd, int enabled) {
#if defined(__linux__)
    return ioctl(fd, FIONBIO, &enabled) < 0 ? errno : 0;
#else
    int previous = fcntl(fd, F_GETFL);
    if (previous < 0) return errno;
    int next = enabled ? previous | O_NONBLOCK : previous & ~O_NONBLOCK;
    if (previous != next && fcntl(fd, F_SETFL, next) < 0) return errno;
    return 0;
#endif
}

// default_read_to_end::small_probe_read. After reading, allocation failure is
// unrecoverable because the data has already been consumed from the pipe.
static int codex_process_probe_read(int fd, unsigned char **bytes, size_t *length,
                                    size_t *capacity, size_t *read_count) {
    unsigned char probe[32];
    ssize_t count;
    do { count = read(fd, probe, sizeof(probe)); } while (count < 0 && errno == EINTR);
    if (count < 0) return errno;
    if (count) {
        if (codex_process_reserve(bytes, *length, capacity, (size_t)count)) abort();
        memcpy(*bytes + *length, probe, (size_t)count);
        *length += (size_t)count;
        (*bytes)[*length] = 0;
    }
    *read_count = (size_t)count;
    return 0;
}

// std/io/mod.rs::default_read_to_end specialized to FileDesc::read_buf with
// no size hint. It retains both small probes, fallible reserve, short-read
// heuristics, and Interrupted retry. FileDesc directly initializes only the
// bytes returned by read, so no unfilled initialized bytes remain to carry.
// EAGAIN/EWOULDBLOCK is handled only by read_output's multiplexing caller.
static int codex_process_read_to_end(int fd, unsigned char **bytes, size_t *length,
                                    size_t *capacity, int *eof) {
    const size_t start_capacity = *capacity;
    size_t max_read_size = 8192; // DEFAULT_BUF_SIZE with size_hint=None.
    size_t consecutive_short_reads = 0;
    size_t count = 0;
    *eof = 0;
    // Avoid inflating empty/small vectors before observing any input.
    if (*capacity - *length < 32) {
        int code = codex_process_probe_read(fd, bytes, length, capacity, &count);
        if (code) return code;
        if (count == 0) { *eof = 1; return 0; }
    }
    for (;;) {
        if (*length == *capacity && *capacity == start_capacity) {
            // An exact fit might be EOF; probe before doubling capacity.
            int code = codex_process_probe_read(fd, bytes, length, capacity, &count);
            if (code) return code;
            if (count == 0) { *eof = 1; return 0; }
        }
        if (*length == *capacity && codex_process_reserve(bytes, *length, capacity, 32))
            return -1; // TryReserveError -> ErrorKind::OutOfMemory.
        size_t buffer_length = *capacity - *length;
        if (buffer_length > max_read_size) buffer_length = max_read_size;
        // sys/fd/unix.rs caps OS read counts. Apple's libc rejects >INT_MAX;
        // other POSIX systems leave requests larger than SSIZE_MAX unspecified.
        size_t syscall_length = buffer_length;
#if defined(__APPLE__)
        if (syscall_length > INT_MAX) syscall_length = INT_MAX;
#else
        if (syscall_length > (size_t)SSIZE_MAX) syscall_length = (size_t)SSIZE_MAX;
#endif
        ssize_t received;
        do { received = read(fd, *bytes + *length, syscall_length); }
        while (received < 0 && errno == EINTR);
        if (received < 0) return errno;
        count = (size_t)received;
        *length += count;
        (*bytes)[*length] = 0;
        if (count == 0) { *eof = 1; return 0; }
        int fully_initialized = count == buffer_length;
        if (count < buffer_length) ++consecutive_short_reads;
        else consecutive_short_reads = 0;
        // Two short reads without initializing the spare capacity remove the
        // read-size cap. This retains upstream's Windows/disk heuristics.
        if (!fully_initialized && consecutive_short_reads > 1) max_read_size = SIZE_MAX;
        if (buffer_length >= max_read_size && count == buffer_length)
            max_read_size = max_read_size > SIZE_MAX / 2 ? SIZE_MAX : max_read_size * 2;
    }
}

static int codex_process_read_output(int out, unsigned char **stdout_bytes,
                                     size_t *stdout_len, int err,
                                     unsigned char **stderr_bytes, size_t *stderr_len) {
    size_t capacities[2] = {0, 0};
    int eof = 0;
    if (out < 0 && err < 0) return 0;
    if (out < 0) return codex_process_read_to_end(err, stderr_bytes, stderr_len, &capacities[1], &eof);
    if (err < 0) return codex_process_read_to_end(out, stdout_bytes, stdout_len, &capacities[0], &eof);
    // Both pipes must be nonblocking so one cannot prevent draining the other.
    int code = codex_process_nonblocking(out, 1);
    if (code) return code;
    code = codex_process_nonblocking(err, 1);
    if (code) return code;
    struct pollfd fds[2] = {{out, POLLIN, 0}, {err, POLLIN, 0}};
    for (;;) {
        int ready;
        do { ready = poll(fds, 2, -1); } while (ready < 0 && errno == EINTR);
        if (ready < 0) return errno;
        if (fds[0].revents) {
            code = codex_process_read_to_end(out, stdout_bytes, stdout_len, &capacities[0], &eof);
            if (code && code != EWOULDBLOCK && code != EAGAIN) return code;
            if (eof) {
                code = codex_process_nonblocking(err, 0);
                if (code) return code;
                return codex_process_read_to_end(err, stderr_bytes, stderr_len, &capacities[1], &eof);
            }
        }
        if (fds[1].revents) {
            code = codex_process_read_to_end(err, stderr_bytes, stderr_len, &capacities[1], &eof);
            if (code && code != EWOULDBLOCK && code != EAGAIN) return code;
            if (eof) {
                code = codex_process_nonblocking(out, 0);
                if (code) return code;
                return codex_process_read_to_end(out, stdout_bytes, stdout_len, &capacities[0], &eof);
            }
        }
    }
}

static int32_t codex_process_output(const char *executable, size_t executable_len,
        char **argv, const size_t *argv_lens, char **envp, const size_t *envp_lens,
        const size_t *envp_key_lens,
        int path_changed, int stdin_mode, int stdout_mode, int stderr_mode,
        unsigned char **out_bytes, size_t *out_len, unsigned char **err_bytes,
        size_t *err_len, int32_t *status, int *capture_failed, int *error_tag) {
    // Unix CStrings were validated in command.c.v at the source capture stage.
    (void)executable_len; (void)argv_lens; (void)envp_lens; (void)envp_key_lens;
    *out_bytes = NULL; *out_len = 0; *err_bytes = NULL; *err_len = 0;
    *status = 0; *capture_failed = 0; *error_tag = 0;
    int ours[3] = {-1, -1, -1}, theirs[3] = {-1, -1, -1};
    int modes[3] = {stdin_mode, stdout_mode, stderr_mode};
    int code = 0;
    for (int i = 0; i < 3; ++i) {
        code = codex_process_setup_io(modes[i], i == 0, &ours[i], &theirs[i]);
        if (code) goto done;
    }
    pid_t pid;
    if (codex_process_can_spawn(executable, path_changed))
        code = codex_process_posix_spawn(executable, argv, envp, theirs, &pid);
    else
        code = codex_process_fork(executable, argv, envp, theirs, &pid);
    if (code) goto done;
    for (int i = 0; i < 3; ++i) codex_process_close(&theirs[i]);
    // sys/process/mod.rs drops piped stdin immediately before collecting output.
    codex_process_close(&ours[0]);
    code = codex_process_read_output(ours[1], out_bytes, out_len, ours[2], err_bytes, err_len);
    if (code) {
        *capture_failed = 1;
        if (code == -1) { *error_tag = 7; code = 0; }
        goto done;
    }
    code = codex_process_wait(pid, status);
done:
    for (int i = 0; i < 3; ++i) {
        codex_process_close(&ours[i]); codex_process_close(&theirs[i]);
    }
    return code;
}
#endif
