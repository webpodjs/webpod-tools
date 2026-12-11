/* <sys/statfs.h>: WASI has no file system statistics (ENOSYS). */
#ifndef WEBPOD_BUSYBOX_STATFS_H
#define WEBPOD_BUSYBOX_STATFS_H
#include <errno.h>
#include <sys/statvfs.h>
struct statfs { long f_type, f_bsize; unsigned long f_blocks, f_bfree, f_bavail, f_files, f_ffree; struct { int __val[2]; } f_fsid; long f_namelen, f_frsize, f_flags, f_spare[4]; };
static inline int statfs(const char *p, struct statfs *b) { (void)p; (void)b; errno = ENOSYS; return -1; }
static inline int fstatfs(int fd, struct statfs *b) { (void)fd; (void)b; errno = ENOSYS; return -1; }
#endif
