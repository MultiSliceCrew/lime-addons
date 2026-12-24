#include "bionic.h"

typedef struct
{
	int fd;
	long len;
} AA;

void *AAssetManager_fromJava(void *e, void *o)
{
	return (void *)1;
}

void *AAssetManager_open(void *m, const char *n, int mode)
{
	char p[2048];
	snprintf(p, 2048, "%s/%s", getenv("SIM_ASSETS"), n);
	int fd = open(p, 0);
	if (fd < 0)
	{
		L("[asset] %s is missing\n", n);
		return 0;
	}
	AA *a = malloc(sizeof(AA));
	a->fd = fd;
	a->len = lseek64(fd, 0, 2);
	lseek64(fd, 0, 0);
	return a;
}

void AAsset_close(AA *a)
{
	close(a->fd);
	free(a);
}

int64_t AAsset_getLength64(AA *a)
{
	return a->len;
}

int AAsset_read(AA *a, void *b, size_t n)
{
	return read(a->fd, b, n);
}

int64_t AAsset_seek64(AA *a, int64_t o, int w)
{
	return lseek64(a->fd, o, w);
}

void ALooper_acquire(void *l)
{
}

void ALooper_release(void *l)
{
}

void ALooper_wake(void *l)
{
}

void *ALooper_prepare(int o)
{
	return (void *)8;
}

void *ALooper_forThread(void)
{
	return (void *)8;
}

int ALooper_pollOnce(int t, int *a, int *b, void **c)
{
	if (t < 0 || t > 50)
		t = 50;
	usleep(t * 1000);
	return -3;
}

int ALooper_pollAll(int t, int *a, int *b, void **c)
{
	return ALooper_pollOnce(t, a, b, c);
}

void *ANativeWindow_fromSurface(void *e, void *s)
{
	return (void *)16;
}

int ANativeWindow_getFormat(void *w)
{
	return 1;
}

int ANativeWindow_getHeight(void *w)
{
	return 1440;
}

int ANativeWindow_getWidth(void *w)
{
	return 2304;
}

void ANativeWindow_release(void *w)
{
}

void ANativeWindow_acquire(void *w)
{
}

int ANativeWindow_setBuffersGeometry(void *w, int a, int b, int f)
{
	return 0;
}

void *ASensorManager_getInstance(void)
{
	return (void *)8;
}

int ASensorManager_getSensorList(void *m, void **l)
{
	static void *e[1];
	*l = e;
	return 0;
}

void *ASensorManager_createEventQueue(void *m, void *l, int i, void *c, void *d)
{
	return (void *)8;
}

int ASensorManager_destroyEventQueue(void *m, void *q)
{
	return 0;
}

int ASensorEventQueue_disableSensor(void *q, void *s)
{
	return 0;
}

int ASensorEventQueue_enableSensor(void *q, void *s)
{
	return 0;
}

long ASensorEventQueue_getEvents(void *q, void *e, size_t n)
{
	return 0;
}

int ASensorEventQueue_setEventRate(void *q, void *s, int r)
{
	return 0;
}

int ASensor_getMinDelay(void *s)
{
	return 0;
}

const char *ASensor_getName(void *s)
{
	return "x";
}

int ASensor_getType(void *s)
{
	return 1;
}
