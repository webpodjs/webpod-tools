/* webpod-wasix: epoll and eventfd on wasix-lite (common/webpod-wasix.h): Linux's API (wasix-include/sys/epoll.h,
 * sys/eventfd.h) on wasix_32v1's epoll_create, epoll_ctl, epoll_wait and fd_event, as wasix-libc lowers them: a
 * __wasi_epoll_event_t is 32 bytes (events, then __wasi_epoll_data_t: ptr, fd, data1, data2), its event bits WASIX's
 * own, its op 0 add, 1 mod, 2 del; epoll_wait's timeout in ns (all ones: none); fd_event's flags SEMAPHORE (1). The
 * runner's epoll is level-triggered, EPOLLET as that, EPOLLONESHOT off once reported. */
#define _GNU_SOURCE
#include <errno.h>
#include <fcntl.h>
#include <signal.h>
#include <stdint.h>
#include <string.h>
#include <sys/epoll.h>
#include <sys/eventfd.h>
#include <unistd.h>
#include "webpod-wasix.h"

typedef struct {
  uint32_t events;
  uint32_t pad;
  uint32_t ptr, fd, data1, pad2;
  uint64_t data2;
} wasix_epoll_event;
_Static_assert(sizeof(wasix_epoll_event) == 32, "__wasi_epoll_event_t");

int32_t __wasix_epoll_create(int32_t ret_fd) WASIX_IMPORT(epoll_create);
int32_t __wasix_epoll_ctl(int32_t epfd, int32_t op, int32_t fd, int32_t event) WASIX_IMPORT(epoll_ctl);
int32_t __wasix_epoll_wait(int32_t epfd, int32_t event, int32_t maxevents, int64_t timeout, int32_t ret_nevents) WASIX_IMPORT(epoll_wait);
int32_t __wasix_fd_event(int64_t initial_val, int32_t flags, int32_t ret_fd) WASIX_IMPORT(fd_event);

/* (weak: a program without signals does not link them for epoll_pwait) */
extern int sigprocmask(int, const sigset_t *restrict, sigset_t *restrict) __attribute__((__weak__));

static const struct { uint32_t linux_bit, wasix_bit; } BITS[] = {
  {EPOLLIN, 1}, {EPOLLOUT, 2}, {EPOLLRDHUP, 4}, {EPOLLPRI, 8}, {EPOLLERR, 16}, {EPOLLHUP, 32}, {EPOLLET, 64}, {EPOLLONESHOT, 128},
};
static uint32_t to_wasix(uint32_t e) {
  uint32_t w = 0;
  if (e & (EPOLLRDNORM | EPOLLRDBAND)) e |= EPOLLIN;
  if (e & (EPOLLWRNORM | EPOLLWRBAND)) e |= EPOLLOUT;
  for (size_t i = 0; i < sizeof BITS / sizeof *BITS; i++) if (e & BITS[i].linux_bit) w |= BITS[i].wasix_bit;
  return w;
}
static uint32_t to_linux(uint32_t w) {
  uint32_t e = 0;
  for (size_t i = 0; i < sizeof BITS / sizeof *BITS; i++) if (w & BITS[i].wasix_bit) e |= BITS[i].linux_bit;
  return e;
}
static int fail(int32_t err) { errno = err; return -1; }
/* FD_CLOEXEC and O_NONBLOCK of a new fd, as their flags ask */
static int with_flags(int fd, int cloexec, int nonblock) {
  if (cloexec && fcntl(fd, F_SETFD, FD_CLOEXEC) < 0) { close(fd); return -1; }
  if (nonblock && fcntl(fd, F_SETFL, O_NONBLOCK) < 0) { close(fd); return -1; }
  return fd;
}

int epoll_create1(int flags) {
  if (flags & ~EPOLL_CLOEXEC) return fail(EINVAL);
  int32_t fd;
  int32_t err = __wasix_epoll_create((int32_t)(uintptr_t)&fd);
  if (err) return fail(err);
  return with_flags(fd, flags & EPOLL_CLOEXEC, 0);
}
int epoll_create(int size) { return size <= 0 ? fail(EINVAL) : epoll_create1(0); }

int epoll_ctl(int epfd, int op, int fd, struct epoll_event *event) {
  int32_t wop = op == EPOLL_CTL_ADD ? 0 : op == EPOLL_CTL_MOD ? 1 : op == EPOLL_CTL_DEL ? 2 : -1;
  if (wop < 0) return fail(EINVAL);
  wasix_epoll_event w;
  memset(&w, 0, sizeof w);
  if (wop != 2) {
    if (!event) return fail(EFAULT);
    w.events = to_wasix(event->events);
    w.fd = (uint32_t)fd;
    w.data2 = event->data.u64;
  }
  int32_t err = __wasix_epoll_ctl(epfd, wop, fd, (int32_t)(uintptr_t)&w);
  return err ? fail(err) : 0;
}

int epoll_wait(int epfd, struct epoll_event *events, int maxevents, int timeout) {
  if (maxevents <= 0) return fail(EINVAL);
  if (maxevents > 1024) maxevents = 1024;
  wasix_epoll_event got[maxevents];
  uint32_t n = 0;
  int64_t ns = timeout < 0 ? -1 : (int64_t)timeout * 1000000;
  int32_t err = __wasix_epoll_wait(epfd, (int32_t)(uintptr_t)got, maxevents, ns, (int32_t)(uintptr_t)&n);
  if (err) return fail(err);
  for (uint32_t i = 0; i < n; i++) {
    events[i].events = to_linux(got[i].events);
    events[i].data.u64 = got[i].data2;
  }
  return (int)n;
}

int epoll_pwait(int epfd, struct epoll_event *events, int maxevents, int timeout, const sigset_t *sigmask) {
  sigset_t old;
  if (sigmask && sigprocmask) sigprocmask(SIG_SETMASK, sigmask, &old);
  int r = epoll_wait(epfd, events, maxevents, timeout), e = errno;
  if (sigmask && sigprocmask) sigprocmask(SIG_SETMASK, &old, NULL);
  errno = e;
  return r;
}

int eventfd(unsigned int initval, int flags) {
  if (flags & ~(EFD_SEMAPHORE | EFD_CLOEXEC | EFD_NONBLOCK)) return fail(EINVAL);
  int32_t fd;
  int32_t err = __wasix_fd_event((int64_t)initval, flags & EFD_SEMAPHORE ? 1 : 0, (int32_t)(uintptr_t)&fd);
  if (err) return fail(err);
  return with_flags(fd, flags & EFD_CLOEXEC, flags & EFD_NONBLOCK);
}
int eventfd_read(int fd, eventfd_t *value) { return read(fd, value, sizeof *value) == sizeof *value ? 0 : -1; }
int eventfd_write(int fd, eventfd_t value) { return write(fd, &value, sizeof value) == sizeof value ? 0 : -1; }
