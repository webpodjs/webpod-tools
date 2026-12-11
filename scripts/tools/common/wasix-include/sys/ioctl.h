/* webpod-wasix (common/webpod-wasix-tty.c): ioctl with a terminal's window size, TIOCGWINSZ from the runner's
 * tty_get; the other requests are wasi-libc's ioctl's. */
#ifndef WEBPOD_WASIX_SYS_IOCTL_H
#define WEBPOD_WASIX_SYS_IOCTL_H
#include_next <sys/ioctl.h>
#ifdef __cplusplus
extern "C" {
#endif
int __webpod_ioctl(int, int, ...);
#ifdef __cplusplus
}
#endif
#define ioctl __webpod_ioctl
#endif
