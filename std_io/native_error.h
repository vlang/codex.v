// Rust 1.95 std/sys/io/error/unix.rs selected native decoder and formatter.
// Source: 59807616e1fa2540724bfbac14d7976d7e4a3860; MIT: ../std_iter/LICENSE-RUST-MIT.
#ifndef CODEX_STD_IO_NATIVE_ERROR_H
#define CODEX_STD_IO_NATIVE_ERROR_H
#include <stdint.h>
#include <stddef.h>
#include <errno.h>
#include <string.h>
#ifndef _WIN32
static int codex_io_error_kind(int code) {
    switch (code) {
    case E2BIG:
        return 34; // ArgumentListTooLong
    case EADDRINUSE:
        return 8; // AddrInUse
    case EADDRNOTAVAIL:
        return 9; // AddrNotAvailable
    case EBUSY:
        return 28; // ResourceBusy
    case ECONNABORTED:
        return 6; // ConnectionAborted
    case ECONNREFUSED:
        return 2; // ConnectionRefused
    case ECONNRESET:
        return 3; // ConnectionReset
    case EDEADLK:
        return 30; // Deadlock
    case EDQUOT:
        return 26; // QuotaExceeded
    case EEXIST:
        return 12; // AlreadyExists
    case EFBIG:
        return 27; // FileTooLarge
    case EHOSTUNREACH:
        return 4; // HostUnreachable
    case EINTR:
        return 35; // Interrupted
    case EINVAL:
        return 20; // InvalidInput
    case EISDIR:
        return 15; // IsADirectory
    case ELOOP:
        return 18; // FilesystemLoop
    case ENOENT:
        return 0; // NotFound
    case ENOMEM:
        return 38; // OutOfMemory
    case ENOSPC:
        return 24; // StorageFull
    case ENOSYS:
        return 36; // Unsupported
    case EMLINK:
        return 32; // TooManyLinks
    case ENAMETOOLONG:
        return 33; // InvalidFilename
    case ENETDOWN:
        return 10; // NetworkDown
    case ENETUNREACH:
        return 5; // NetworkUnreachable
    case ENOTCONN:
        return 7; // NotConnected
    case ENOTDIR:
        return 14; // NotADirectory
    case ENOTEMPTY:
        return 16; // DirectoryNotEmpty
    case EPIPE:
        return 11; // BrokenPipe
    case EROFS:
        return 17; // ReadOnlyFilesystem
    case ESPIPE:
        return 25; // NotSeekable
    case ESTALE:
        return 19; // StaleNetworkFileHandle
    case ETIMEDOUT:
        return 22; // TimedOut
    case ETXTBSY:
        return 29; // ExecutableFileBusy
    case EXDEV:
        return 31; // CrossesDevices
    case EINPROGRESS:
        return 39; // InProgress
    case EOPNOTSUPP:
        return 36; // Unsupported
    case EACCES:
    case EPERM:
        return 1; // PermissionDenied
    case EWOULDBLOCK:
        return 13; // WouldBlock
    default:
        if (code == EAGAIN || code == EWOULDBLOCK) return 13;
        return 41;
    }
}
// Rust deliberately selects XSI strerror_r on glibc, not the GNU pointer-returning ABI.
#if defined(__GLIBC__)
extern int __xpg_strerror_r(int, char *, size_t);
#endif
static int codex_io_error_string(int code, char *buffer, size_t length) {
#if defined(__GLIBC__)
    return __xpg_strerror_r(code, buffer, length);
#else
    return strerror_r(code, buffer, length);
#endif
}
#endif
#endif
