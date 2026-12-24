#pragma once
#include <stdarg.h>
#include <stddef.h>
#include <stdint.h>
typedef long ssize_t;
typedef long pthread_t;

typedef struct
{
	int64_t a[7];
} pthread_attr_t;

typedef struct
{
	int32_t a[10];
} pthread_mutex_t;

int printf(const char *, ...);
int snprintf(char *, size_t, const char *, ...);
int vsnprintf(char *, size_t, const char *, va_list);
int dprintf(int, const char *, ...);
void *malloc(size_t);
void *calloc(size_t, size_t);
void free(void *);
void *realloc(void *, size_t);
char *strdup(const char *);
int strcmp(const char *, const char *);
int strncmp(const char *, const char *, size_t);
size_t strlen(const char *);
char *strstr(const char *, const char *);
char *strchr(const char *, int);
char *strrchr(const char *, int);
void *memcpy(void *, const void *, size_t);
void *memset(void *, int, size_t);
void exit(int);
void _exit(int);
char *getenv(const char *);
int setenv(const char *, const char *, int);
int open(const char *, int, ...);
ssize_t read(int, void *, size_t);
ssize_t write(int, const void *, size_t);
int close(int);
long lseek64(int, long, int);
int usleep(unsigned);
int atoi(const char *);
int pthread_create(pthread_t *, const void *, void *(*)(void *), void *);
int pthread_join(pthread_t, void **);
int gettid(void);
int pthread_attr_init(void *);
int pthread_attr_setstacksize(void *, size_t);
int pthread_mutex_lock(pthread_mutex_t *);
int pthread_mutex_unlock(pthread_mutex_t *);
void *dlopen(const char *, int);
void *dlsym(void *, const char *);
char *dlerror(void);

typedef struct
{
	const char *dli_fname;
	void *dli_fbase;
	const char *dli_sname;
	void *dli_saddr;
} Dl_info;

int dladdr(const void *, Dl_info *);
void abort(void);
int clock_gettime(int, void *);
#define L(...) dprintf(2, __VA_ARGS__)
