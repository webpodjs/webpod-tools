/* busybox on WASI (scripts/tools/busybox): include/compat.h's functions, as a single-user system without devices,
 * other users, a root to change or a working directory by fd would answer: ownership is root's (chown succeeds), the
 * rest fails. vfork fails (ENOSYS): libbb's spawn is posix_spawnp (wasi.patch), what still forks (tar's compressor
 * pipes) says so. sigsuspend, posix_spawnp, popen and pclose are libwebpod-wasix's in the wasix-lite build (weak here: the wasip1 build's). */
#include <errno.h>
#include <stdio.h>
#include <string.h>
#include <sys/types.h>
#include "include/compat.h"

int chown(const char *p, uid_t u, gid_t g) { (void)p; (void)u; (void)g; return 0; }
int fchown(int f, uid_t u, gid_t g) { (void)f; (void)u; (void)g; return 0; }
int lchown(const char *p, uid_t u, gid_t g) { (void)p; (void)u; (void)g; return 0; }
int mknod(const char *p, mode_t m, dev_t d) { (void)p; (void)m; (void)d; errno = EPERM; return -1; }
int setuid(uid_t u) { if (u == 0) return 0; errno = EPERM; return -1; }
int setgid(gid_t g) { if (g == 0) return 0; errno = EPERM; return -1; }
int seteuid(uid_t u) { return setuid(u); }
int setegid(gid_t g) { return setgid(g); }
int getgroups(int n, gid_t *l) { if (n > 0) l[0] = 0; return 1; }
int initgroups(const char *u, gid_t g) { (void)u; (void)g; return 0; }
void endgrent(void) {}
int chroot(const char *p) { (void)p; errno = EPERM; return -1; }
int fchdir(int f) { (void)f; errno = ENOSYS; return -1; }
int settimeofday(const struct timeval *t, const struct timezone *z) { (void)t; (void)z; errno = EPERM; return -1; }
int ttyname_r(int f, char *b, size_t n) { (void)f; if (n < 9) return ERANGE; strcpy(b, "/dev/tty"); return 0; }
pid_t setsid(void) { errno = EPERM; return -1; }
int vfork(void) { errno = ENOSYS; return -1; }
__attribute__((__weak__)) int sigsuspend(const sigset_t *m) { (void)m; errno = EINTR; return -1; }
/* The wasip1 build starts no process (libwebpod-wasix's in the wasix-lite one). */
struct posix_spawn_file_actions;
__attribute__((__weak__)) FILE *popen(const char *cmd, const char *mode) { (void)cmd; (void)mode; errno = ENOSYS; return NULL; }
__attribute__((__weak__)) int pclose(FILE *f) { (void)f; errno = ECHILD; return -1; }
__attribute__((__weak__)) int posix_spawnp(pid_t *pid, const char *file, const void *actions, const void *attr, char *const argv[], char *const envp[]) { (void)pid; (void)file; (void)actions; (void)attr; (void)argv; (void)envp; return ENOSYS; }
int sched_getaffinity(pid_t p, size_t n, void *s) { (void)p; if (n) { memset(s, 0, n); ((unsigned char *)s)[0] = 1; } return 0; }
