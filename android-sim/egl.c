#include "bionic.h"
static int frames;
static __thread void *cur;

void *eglGetDisplay(void *d)
{
	return (void *)1;
}

int eglInitialize(void *d, int *a, int *b)
{
	if (a)
		*a = 1;
	if (b)
		*b = 5;
	return 1;
}

int eglTerminate(void *d)
{
	return 1;
}

void *eglGetProcAddress(const char *n)
{
	static void *g;
	if (!g)
		g = dlopen("libGLESv2.so", 2);
	void *p = dlsym(g, n);
	if (!p)
		p = dlsym(dlopen("libEGL.so", 2), n);
	return p;
}

int eglChooseConfig(void *d, const int *a, void **c, int n, int *r)
{
	if (c && n > 0)
		c[0] = (void *)3;
	*r = 1;
	return 1;
}

int eglGetConfigs(void *d, void **c, int n, int *r)
{
	return eglChooseConfig(d, 0, c, n, r);
}

void *eglCreateContext(void *d, void *c, void *s, const int *a)
{
	static long i = 100;
	return (void *)i++;
}

int eglDestroyContext(void *d, void *c)
{
	return 1;
}

void *eglCreatePbufferSurface(void *d, void *c, const int *a)
{
	return (void *)5;
}

void *eglCreateWindowSurface(void *d, void *c, void *w, const int *a)
{
	return (void *)6;
}

int eglDestroySurface(void *d, void *s)
{
	return 1;
}

int eglMakeCurrent(void *d, void *a, void *b, void *c)
{
	cur = c;
	return 1;
}

int eglSwapBuffers(void *d, void *s)
{
	frames++;
	if (frames == 1 || frames == 10 || frames % 100 == 0)
		L("[egl] frame %d\n", frames);
	usleep(4000);
	return 1;
}

int eglSwapInterval(void *d, int i)
{
	return 1;
}

const char *eglQueryString(void *d, int n)
{
	return n == 0x3054 ? "1.5 Android" : n == 0x3055 ? "EGL_KHR_create_context EGL_KHR_fence_sync EGL_KHR_gl_colorspace" : "Android";
}

int eglGetConfigAttrib(void *d, void *c, int a, int *v)
{
	switch (a)
	{
	case 0x3020:
		*v = 32;
		break;
	case 0x3021:
	case 0x3022:
	case 0x3023:
	case 0x3024:
		*v = 8;
		break;
	case 0x3025:
		*v = 24;
		break;
	case 0x3026:
		*v = 8;
		break;
	case 0x302E:
		*v = 1;
		break;
	case 0x3033:
		*v = 5;
		break;
	case 0x3040:
		*v = 0x45;
		break;
	default:
		*v = 0;
	}
	return 1;
}

int eglWaitNative(int e)
{
	return 1;
}

int eglWaitGL(void)
{
	return 1;
}

int eglBindAPI(int a)
{
	return 1;
}

int eglGetError(void)
{
	return 0x3000;
}

void *eglGetCurrentSurface(int r)
{
	return (void *)6;
}

void *eglGetCurrentContext(void)
{
	return cur;
}

void *eglGetCurrentDisplay(void)
{
	return (void *)1;
}

int eglSurfaceAttrib(void *d, void *s, int a, int v)
{
	return 1;
}

int eglQuerySurface(void *d, void *s, int a, int *v)
{
	*v = a == 0x3057 ? 2304 : a == 0x3056 ? 1440 : 0;
	return 1;
}

int eglQueryContext(void *d, void *c, int a, int *v)
{
	*v = 3;
	return 1;
}

void *eglGetPlatformDisplay(int p, void *n, const void *a)
{
	return (void *)1;
}
