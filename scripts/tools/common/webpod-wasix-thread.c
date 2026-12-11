/* webpod-wasix: threads on wasix-lite (common/webpod-wasix.h; the threads build alone, WEBPOD_WASIX_THREADS): a new
 * thread starts with its creator's signal mask, as POSIX has it (wasi-libc's pthread_create, which has no signals,
 * gives it none). pthread_create, linked with -Wl,--wrap=pthread_create (WEBPOD_WASIX_THREADS_LIBS), takes the mask
 * and sets it in the thread before its start routine; a program without webpod-wasix's signals (webpod-wasix-signal.c)
 * has no mask, and its pthread_create is wasi-libc's. C11's thrd_create, which calls wasi-libc's own, starts a thread
 * with none blocked. The threads themselves are wasi-libc's: its import wasi.thread-spawn and export
 * wasi_thread_start (wasi-threads), on the module's shared memory (docs/design/wasix-lite.md §2.4).
 * pthread_exit and pthread_kill, which wasi-libc has not, are here (below): pthread_exit's unwinding is the runner's
 * (thread_exit, then wasi_thread_start again), pthread_kill the runner's thread_signal of the thread's tid; with
 * -Wl,--wrap=_pthread_cleanup_push and _pthread_cleanup_pop, pthread_exit runs the cleanup handlers.
 * Its futex waits (wasi-libc's __wasilibc_futex_wait, under pthread's mutexes, conditions and joins and the
 * semaphores: memory.atomic.wait32, which no signal interrupts) are in slices of 100 ms here, wasi-libc's weak
 * __wasilibc_futex_wait_maybe_busy taken: between two, a sched_yield, at whose return the runner gives the thread the
 * signals it has for it (a process's to the main thread, §2.4), their handlers or their default action (a SIGTERM
 * ends a process whose main thread waits in a join); a wait in which a handler ran answers EINTR, as Linux's futex
 * wait does, which sem_wait and sem_timedwait return (CPython's locks: a KeyboardInterrupt), pthread's mutexes,
 * conditions and joins waiting again. Otherwise the instruction's answers: 0 woken, EWOULDBLOCK not equal,
 * ETIMEDOUT its time used up. */
#include <errno.h>
#include <pthread.h>
#include <signal.h>
#include <stdint.h>
#include <stdlib.h>
#include <wasi/api.h>
#include <stdatomic.h>
#include "webpod-wasix.h"

/* (weak: linked only when the program has webpod-wasix's signals for other reasons) */
extern int sigprocmask(int, const sigset_t *restrict, sigset_t *restrict) __attribute__((__weak__));
int __real_pthread_create(pthread_t *restrict, const pthread_attr_t *restrict, void *(*)(void *), void *restrict);
void __real__pthread_cleanup_push(struct __ptcb *, void (*)(void *), void *);
void __real__pthread_cleanup_pop(struct __ptcb *, int);
/* (wasi-libc's, pthread_key_create.c's: the thread's keys' destructors) */
void __pthread_tsd_run_dtors(void);

int32_t __wasix_thread_id(int32_t ret_tid) WASIX_IMPORT(thread_id);
int32_t __wasix_thread_signal(int32_t tid, int32_t sig) WASIX_IMPORT(thread_signal);
_Noreturn void __wasix_thread_exit(int32_t code) WASIX_IMPORT(thread_exit);

struct start {
  void *(*routine)(void *);
  void *arg;
  sigset_t mask;
  _Atomic int ready;
};

/* The threads pthread_create started and their runner's tids (pthread_kill's thread_signal), the main thread's 1; how
 * many of them run (a main thread's pthread_exit waits for none). */
#define MAX_THREADS 128
static struct { pthread_t t; int32_t tid; } tids[MAX_THREADS];
static pthread_mutex_t tids_lock = PTHREAD_MUTEX_INITIALIZER;
static _Atomic int live;
static pthread_t main_thread;
__attribute__((constructor)) static void note_main(void) { main_thread = pthread_self(); }

static void note(pthread_t t, int32_t tid) {
  pthread_mutex_lock(&tids_lock);
  for (int i = 0; i < MAX_THREADS; i++) if (!tids[i].t) { tids[i].t = t; tids[i].tid = tid; break; }
  pthread_mutex_unlock(&tids_lock);
}
static int32_t tid_of(pthread_t t) {
  int32_t tid = 0;
  pthread_mutex_lock(&tids_lock);
  for (int i = 0; i < MAX_THREADS; i++) if (tids[i].t == t) { tid = tids[i].tid; break; }
  pthread_mutex_unlock(&tids_lock);
  return tid;
}

/* pthread_exit on a thread pthread_create started: its value and a flag, its own; the cleanup handlers it pushed */
static _Thread_local int exiting;
static _Thread_local void *exit_value;
static _Thread_local struct __ptcb *cleanups;

static void *ended(void *value) {
  pthread_t self = pthread_self();
  pthread_mutex_lock(&tids_lock);
  for (int i = 0; i < MAX_THREADS; i++) if (tids[i].t == self) { tids[i].t = 0; break; }
  pthread_mutex_unlock(&tids_lock);
  atomic_fetch_sub(&live, 1);
  __builtin_wasm_memory_atomic_notify((int *)&live, -1);
  return value;
}

static void *start(void *p) {
  /* wasi_thread_start again, after pthread_exit's thread_exit unwound the thread (the runner's second call, as the
   * export __webpod_thread_exiting says): the start routine's value is pthread_exit's, and wasi-libc's end of a thread
   * follows (its keys' destructors, a joiner woken, a detached thread's stack freed) */
  if (exiting) return ended(exit_value);
  struct start *s = p;
  void *(*routine)(void *) = s->routine, *arg = s->arg;
  if (sigprocmask) sigprocmask(SIG_SETMASK, &s->mask, NULL);
  int32_t tid = 0;
  (void)__wasix_thread_id((int32_t)(uintptr_t)&tid);
  note(pthread_self(), tid);
  /* (its creator frees s once this is set) */
  atomic_store(&s->ready, 1);
  __builtin_wasm_memory_atomic_notify((int *)&s->ready, 1);
  return ended(routine(arg));
}

int __wrap_pthread_create(pthread_t *restrict thread, const pthread_attr_t *restrict attr, void *(*routine)(void *),
                          void *restrict arg) {
  struct start *s = calloc(1, sizeof *s);
  if (!s) return EAGAIN;
  s->routine = routine;
  s->arg = arg;
  if (sigprocmask) sigprocmask(SIG_BLOCK, NULL, &s->mask);
  atomic_fetch_add(&live, 1);
  int e = __real_pthread_create(thread, attr, start, s);
  if (e) { atomic_fetch_sub(&live, 1); free(s); return e; }
  /* (the runner's thread-spawn returns once the thread runs: its tid is noted at once) */
  while (!atomic_load(&s->ready)) __builtin_wasm_memory_atomic_wait32((int *)&s->ready, 0, 10000000);
  free(s);
  return 0;
}

void __wrap__pthread_cleanup_push(struct __ptcb *cb, void (*f)(void *), void *x) {
  __real__pthread_cleanup_push(cb, f, x);
  cleanups = cb;
}
void __wrap__pthread_cleanup_pop(struct __ptcb *cb, int run) {
  cleanups = cb->__next;
  __real__pthread_cleanup_pop(cb, run);
}

/* (the runner asks it after a thread's thread_exit: 1, call wasi_thread_start again) */
__attribute__((__export_name__("__webpod_thread_exiting"))) int __webpod_thread_exiting(void) { return exiting; }

/* pthread_exit: its cleanup handlers, last pushed first, while their frames are there; then, on a thread
 * pthread_create started, thread_exit, which the runner unwinds as wasm cannot (no Wasm exceptions) and then starts the
 * thread's wasi_thread_start again, whose start routine returns the value (start, above). The main thread's: its keys'
 * destructors, then it waits for the other threads' end and exits 0, as Linux's process does at its last thread's end;
 * it still takes the process's signals meanwhile. A C++ object's destructor in the frames it leaves does not run. */
_Noreturn void pthread_exit(void *value) {
  while (cleanups) __wrap__pthread_cleanup_pop(cleanups, 1);
  if (pthread_self() != main_thread) {
    exit_value = value;
    exiting = 1;
    __wasix_thread_exit(0);
  }
  __pthread_tsd_run_dtors();
  for (int n; (n = atomic_load(&live)) > 0;) {
    __builtin_wasm_memory_atomic_wait32((int *)&live, n, 100000000);
    (void)__wasi_sched_yield();
  }
  exit(0);
}

/* pthread_kill: the runner's thread_signal of its tid (the thread's own mask holds it as its other signals); to
 * itself raise's; a thread that ended ESRCH */
int pthread_kill(pthread_t t, int sig) {
  if (sig < 0 || sig >= _NSIG) return EINVAL;
  if (pthread_equal(t, pthread_self())) return sig && raise(sig) ? errno : 0;
  int32_t tid = pthread_equal(t, main_thread) ? 1 : tid_of(t);
  if (!tid) return ESRCH;
  return sig ? __wasix_thread_signal(tid, sig) : 0;
}

/* (weak: a program without webpod-wasix's signals has no handlers) */
extern unsigned __webpod_wasix_handled(void) __attribute__((__weak__));
#define SLICE_NS 100000000LL

int __wasilibc_futex_wait_maybe_busy(volatile void *addr, int val, int64_t max_wait_ns) {
  unsigned before = __webpod_wasix_handled ? __webpod_wasix_handled() : 0;
  __wasi_timestamp_t start = 0, now = 0;
  if (max_wait_ns >= 0) (void)__wasi_clock_time_get(__WASI_CLOCKID_MONOTONIC, 1, &start);
  for (;;) {
    int64_t slice = SLICE_NS;
    if (max_wait_ns >= 0) {
      (void)__wasi_clock_time_get(__WASI_CLOCKID_MONOTONIC, 1, &now);
      int64_t left = max_wait_ns - (int64_t)(now - start);
      if (left <= 0) return -ETIMEDOUT;
      if (left < slice) slice = left;
    }
    int r = __builtin_wasm_memory_atomic_wait32((int *)addr, val, slice);
    if (r == 0) return 0;
    if (r == 1) return -EWOULDBLOCK;
    (void)__wasi_sched_yield();
    if (__webpod_wasix_handled && __webpod_wasix_handled() != before) return -EINTR;
  }
}
