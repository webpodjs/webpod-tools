/* <sys/ioctl.h>: wasi-libc's, with a terminal's window size (Linux's struct winsize and its requests), which WASI
 * preview 1 has not (wasi-libc's ioctl answers them EINVAL); a program of wasix-lite gets it from the runner
 * (common/wasix-include/sys/ioctl.h). */
#ifndef WEBPOD_SYS_IOCTL_H
#define WEBPOD_SYS_IOCTL_H
#include_next <sys/ioctl.h>
struct winsize { unsigned short ws_row, ws_col, ws_xpixel, ws_ypixel; };
#define TIOCGWINSZ 0x5413
#define TIOCSWINSZ 0x5414
#define TIOCSCTTY 0x540E
#define TIOCNOTTY 0x5422
#define TIOCGPGRP 0x540F
#define TIOCSPGRP 0x5410
#endif
