/* webpod-wasix (WEBPOD_WASIX_CFLAGS): wasi-libc's <pthread.h> and, in the threads build (_REENTRANT), pthread_exit,
 * which wasi-libc's wasm32-wasip1-threads target leaves out (it has no unwinding): webpod-wasix-thread.c's, on
 * wasix-lite's thread_exit (docs/design/wasix-lite.md §2.4). */
#ifndef WEBPOD_WASIX_PTHREAD_H
#define WEBPOD_WASIX_PTHREAD_H
#include_next <pthread.h>
#ifdef _REENTRANT
#ifdef __cplusplus
extern "C" {
#endif
_Noreturn void pthread_exit(void *);
#ifdef __cplusplus
}
#endif
#endif
#endif
