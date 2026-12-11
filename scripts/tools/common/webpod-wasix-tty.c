/* webpod-wasix: a terminal on wasix-lite (common/webpod-wasix.h): tcgetattr and tcsetattr on the runner's tty_get and
 * tty_set (wasix_32v1's __wasi_tty_t: cols, rows, width, height, then stdin_tty, stdout_tty, stderr_tty, echo,
 * line_buffered, line_feeds), as a terminal of Linux's with what the runner's has: ECHO is its echo, ICANON its
 * line_buffered (node's raw mode on the host terminal when off); the other flags are kept as the program set them and
 * read back. TIOCGWINSZ (ioctl) is its size. A file descriptor that is no terminal: ENOTTY. (One terminal: the
 * process's.) */
#include <errno.h>
#include <stdarg.h>
#include <stdint.h>
#include <string.h>
#include <sys/ioctl.h>
#include <termios.h>
#include <unistd.h>
#include "webpod-wasix.h"

#undef ioctl
int ioctl(int, int, ...);

typedef struct {
  uint32_t cols, rows, width, height;
  uint8_t stdin_tty, stdout_tty, stderr_tty, echo, line_buffered, line_feeds;
} __attribute__((__aligned__(4))) wasix_tty_t;
int32_t __wasix_tty_get(int32_t tty) WASIX_IMPORT(tty_get);
int32_t __wasix_tty_set(int32_t tty) WASIX_IMPORT(tty_set);

/* What the program set last (the runner keeps echo and line_buffered only), as Linux's defaults at first. */
static struct termios kept;
static int have;

/* fd 0 to 2 as the runner says; another that is a character device without seeking (/dev/tty opened, as less and vi
 * open it: isatty's test) the same terminal, when the process has one. */
static int terminal(int fd, wasix_tty_t *t) {
  if (fd < 0 || __wasix_tty_get((int32_t)(uintptr_t)t) != 0) return 0;
  if (fd > 2) return (t->stdin_tty || t->stdout_tty || t->stderr_tty) && isatty(fd);
  return fd == 0 ? t->stdin_tty : fd == 1 ? t->stdout_tty : t->stderr_tty;
}

static void defaults(struct termios *t) {
  memset(t, 0, sizeof *t);
  t->c_iflag = ICRNL | IXON | IUTF8;
  t->c_oflag = OPOST | ONLCR;
  t->c_cflag = CS8 | CREAD | B38400;
  t->c_lflag = ISIG | ICANON | ECHO | ECHOE | ECHOK | ECHOCTL | ECHOKE | IEXTEN;
  static const cc_t cc[] = {[VINTR] = 3, [VQUIT] = 28, [VERASE] = 127, [VKILL] = 21, [VEOF] = 4, [VTIME] = 0, [VMIN] = 1, [VSTART] = 17, [VSTOP] = 19, [VSUSP] = 26, [VREPRINT] = 18, [VDISCARD] = 15, [VWERASE] = 23, [VLNEXT] = 22};
  memcpy(t->c_cc, cc, sizeof cc);
  t->c_ispeed = t->c_ospeed = B38400;
}

int tcgetattr(int fd, struct termios *t) {
  wasix_tty_t tty;
  if (!terminal(fd, &tty)) { errno = ENOTTY; return -1; }
  if (!have) { defaults(&kept); have = 1; }
  *t = kept;
  t->c_lflag = (t->c_lflag & ~(tcflag_t)(ECHO | ICANON)) | (tty.echo ? ECHO : 0) | (tty.line_buffered ? ICANON : 0);
  return 0;
}

int tcsetattr(int fd, int action, const struct termios *t) {
  wasix_tty_t tty;
  if (action != TCSANOW && action != TCSADRAIN && action != TCSAFLUSH) { errno = EINVAL; return -1; }
  if (!terminal(fd, &tty)) { errno = ENOTTY; return -1; }
  kept = *t;
  have = 1;
  tty.echo = (t->c_lflag & ECHO) != 0;
  tty.line_buffered = (t->c_lflag & ICANON) != 0;
  if (__wasix_tty_set((int32_t)(uintptr_t)&tty) != 0) { errno = EIO; return -1; }
  return 0;
}

int tcflush(int fd, int queue) { wasix_tty_t tty; (void)queue; if (!terminal(fd, &tty)) { errno = ENOTTY; return -1; } return 0; }
int tcdrain(int fd) { wasix_tty_t tty; if (!terminal(fd, &tty)) { errno = ENOTTY; return -1; } return 0; }
int tcflow(int fd, int action) { wasix_tty_t tty; (void)action; if (!terminal(fd, &tty)) { errno = ENOTTY; return -1; } return 0; }
int tcsendbreak(int fd, int duration) { wasix_tty_t tty; (void)duration; if (!terminal(fd, &tty)) { errno = ENOTTY; return -1; } return 0; }

int __webpod_ioctl(int fd, int request, ...) {
  va_list ap;
  va_start(ap, request);
  void *arg = va_arg(ap, void *);
  va_end(ap);
  if (request == TIOCGWINSZ) {
    wasix_tty_t tty;
    if (!terminal(fd, &tty)) { errno = ENOTTY; return -1; }
    struct winsize *w = arg;
    w->ws_col = (unsigned short)tty.cols;
    w->ws_row = (unsigned short)tty.rows;
    w->ws_xpixel = (unsigned short)tty.width;
    w->ws_ypixel = (unsigned short)tty.height;
    return 0;
  }
  if (request == TIOCSWINSZ || request == TIOCSCTTY || request == TIOCNOTTY || request == TIOCGPGRP || request == TIOCSPGRP) {
    wasix_tty_t tty;
    if (!terminal(fd, &tty)) { errno = ENOTTY; return -1; }
    if (request == TIOCGPGRP) { *(pid_t *)arg = getpid(); return 0; }
    return 0;
  }
  return ioctl(fd, request, arg);
}
