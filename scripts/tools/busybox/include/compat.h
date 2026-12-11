/* busybox on WASI (scripts/tools/busybox, force-included): what wasi-libc, webpod-posix and libwebpod-wasix do not
 * declare that libbb and the applets call (compat.c answers them as a single-user system without devices). */
#ifndef WEBPOD_BUSYBOX_COMPAT_H
#define WEBPOD_BUSYBOX_COMPAT_H
#include <sys/types.h>
#include <signal.h>
#include <stddef.h>
#ifndef SOCK_RDM
#define SOCK_RDM 4
#endif
struct timeval;
struct timezone;
int chown(const char *, uid_t, gid_t);
int fchown(int, uid_t, gid_t);
int lchown(const char *, uid_t, gid_t);
int mknod(const char *, mode_t, dev_t);
int setuid(uid_t);
int setgid(gid_t);
int seteuid(uid_t);
int setegid(gid_t);
int getgroups(int, gid_t *);
int initgroups(const char *, gid_t);
void endgrent(void);
int chroot(const char *);
int fchdir(int);
int settimeofday(const struct timeval *, const struct timezone *);
int ttyname_r(int, char *, size_t);
pid_t setsid(void);
int vfork(void);
int sigsuspend(const sigset_t *);
int sched_getaffinity(pid_t, size_t, void *);
#endif
