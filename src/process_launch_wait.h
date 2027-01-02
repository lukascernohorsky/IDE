/* SPDX-License-Identifier: Apache-2.0 */
/* Internal POSIX launch acknowledgement, shared with the native fixture. */
#ifndef IDE_PROCESS_LAUNCH_WAIT_H
#define IDE_PROCESS_LAUNCH_WAIT_H
#include <errno.h>
#include <poll.h>
#include <stdint.h>
#include <time.h>
#include <unistd.h>

static inline int64_t ide_launch_monotonic_ms(void)
{
    struct timespec now;
    if (clock_gettime(CLOCK_MONOTONIC, &now) < 0) return -1;
    return (int64_t)now.tv_sec * 1000 + now.tv_nsec / 1000000;
}

/* This is only the pre-exec acknowledgement, not a command-runtime
 * timeout. There is one reader and at most one atomic child error write.
 * A CLOEXEC EOF means ready; any child error bytes mean launch failed.
 * The absolute monotonic deadline is not extended by EINTR. */
static inline int ide_wait_launch_ready(int fd, int timeout_ms)
{
    int64_t start = ide_launch_monotonic_ms();
    if (start < 0) return -1;
    int64_t deadline = start + timeout_ms;
    for (;;) {
        int64_t now = ide_launch_monotonic_ms();
        if (now < 0) return -1;
        if (now >= deadline) { errno = ETIMEDOUT; return -1; }
        struct pollfd pfd = {fd, POLLIN, 0};
        int rc = poll(&pfd, 1, (int)(deadline - now));
        if (rc < 0 && errno == EINTR) continue;
        if (rc < 0) return -1;
        if (rc == 0) continue; /* confirm the absolute clock deadline */
        if (pfd.revents & (POLLERR | POLLNVAL)) { errno = EIO; return -1; }
        if (!(pfd.revents & (POLLIN | POLLHUP))) continue;
        int child_error = 0;
        ssize_t n = read(fd, &child_error, sizeof(child_error));
        if (n == 0) return 0;
        if (n < 0 && (errno == EINTR || errno == EAGAIN || errno == EWOULDBLOCK)) continue;
        if (n > 0) errno = n == (ssize_t)sizeof(child_error) && child_error ? child_error : EIO;
        return -1;
    }
}
#endif
