/* webpod-wasix: <sys/eventfd.h> (Linux's API), on wasix-lite's fd_event (webpod-wasix-epoll.c). wasi-libc's wasip1
 * target has none. */
#ifndef _WEBPOD_SYS_EVENTFD_H
#define _WEBPOD_SYS_EVENTFD_H
#include <stdint.h>
#include <fcntl.h>
#ifdef __cplusplus
extern "C" {
#endif

typedef uint64_t eventfd_t;

#define EFD_SEMAPHORE 1
#define EFD_CLOEXEC O_CLOEXEC
#define EFD_NONBLOCK O_NONBLOCK

int eventfd(unsigned int initval, int flags);
int eventfd_read(int fd, eventfd_t *value);
int eventfd_write(int fd, eventfd_t value);

#ifdef __cplusplus
}
#endif
#endif
