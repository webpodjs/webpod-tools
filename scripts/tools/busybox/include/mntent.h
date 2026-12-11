/* <mntent.h>: no mount table on WASI (setmntent: none). */
#ifndef WEBPOD_BUSYBOX_MNTENT_H
#define WEBPOD_BUSYBOX_MNTENT_H
#include <stdio.h>
struct mntent { char *mnt_fsname, *mnt_dir, *mnt_type, *mnt_opts; int mnt_freq, mnt_passno; };
static inline FILE *setmntent(const char *f, const char *m) { (void)f; (void)m; return NULL; }
static inline struct mntent *getmntent(FILE *f) { (void)f; return NULL; }
static inline struct mntent *getmntent_r(FILE *f, struct mntent *e, char *b, int n) { (void)f; (void)e; (void)b; (void)n; return NULL; }
static inline int endmntent(FILE *f) { (void)f; return 1; }
static inline int addmntent(FILE *f, const struct mntent *m) { (void)f; (void)m; return 1; }
static inline char *hasmntopt(const struct mntent *m, const char *o) { (void)m; (void)o; return NULL; }
#endif
