#include "bionic.h"

int __android_log_print(int p, const char *t, const char *f, ...)
{
	char b[4096];
	va_list a;
	va_start(a, f);
	vsnprintf(b, 4096, f, a);
	va_end(a);
	L("[log %d %s] %s\n", p, t ? t : "", b);
	return 1;
}

int __android_log_vprint(int p, const char *t, const char *f, va_list a)
{
	char b[4096];
	vsnprintf(b, 4096, f, a);
	L("[log %d %s] %s\n", p, t ? t : "", b);
	return 1;
}

int __android_log_write(int p, const char *t, const char *m)
{
	L("[log %d %s] %s\n", p, t ? t : "", m);
	return 1;
}

int __android_log_buf_write(int i, int p, const char *t, const char *m)
{
	return __android_log_write(p, t, m);
}

int __android_log_is_loggable(int p, const char *t, int d)
{
	return 1;
}

void __android_log_assert(const char *c, const char *t, const char *f, ...)
{
	char b[4096] = "assert";
	if (f)
	{
		va_list a;
		va_start(a, f);
		vsnprintf(b, 4096, f, a);
		va_end(a);
	}
	L("[log ASSERT %s] %s %s\n", t ? t : "", c ? c : "", b);
	abort();
}
