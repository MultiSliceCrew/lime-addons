#include "bionic.h"
typedef int (*dcb)(void *, void *, void *, int32_t);
typedef void (*ecb)(void *, void *, int);

typedef struct
{
	int fmt, ch, rate, cap, fpc, dir;
	dcb cb;
	void *ud;
	ecb eb;
	void *eu;
	volatile int state;
	pthread_t t;
	int64_t total;
} S;

int AAudio_createStreamBuilder(S **b)
{
	*b = calloc(1, sizeof(S));
	return 0;
}

int AAudioStreamBuilder_delete(S *b)
{
	free(b);
	return 0;
}

#define SET(n) void AAudioStreamBuilder_set##n

SET(DeviceId)(S *s, int v)
{
}

SET(Direction)(S *s, int v)
{
	s->dir = v;
}

SET(SharingMode)(S *s, int v)
{
}

SET(Format)(S *s, int v)
{
	s->fmt = v;
}

SET(ChannelCount)(S *s, int v)
{
	s->ch = v;
}

SET(SampleRate)(S *s, int v)
{
	s->rate = v;
}

SET(BufferCapacityInFrames)(S *s, int v)
{
	s->cap = v;
}

SET(FramesPerDataCallback)(S *s, int v)
{
	s->fpc = v;
}

SET(DataCallback)(S *s, dcb c, void *u)
{
	s->cb = c;
	s->ud = u;
}

SET(ErrorCallback)(S *s, ecb c, void *u)
{
	s->eb = c;
	s->eu = u;
}

SET(PerformanceMode)(S *s, int v)
{
}

SET(Usage)(S *s, int v)
{
}

SET(ContentType)(S *s, int v)
{
}

SET(InputPreset)(S *s, int v)
{
}

SET(AllowedCapturePolicy)(S *s, int v)
{
}

SET(SessionId)(S *s, int v)
{
}

int AAudioStreamBuilder_openStream(S *b, S **o)
{
	if (b->dir == 1)
		return -889;
	S *s = malloc(sizeof(S));
	*s = *b;
	if (!s->fmt)
		s->fmt = 2;
	if (!s->ch)
		s->ch = 2;
	if (!s->rate)
		s->rate = 48000;
	if (!s->cap)
		s->cap = 1920;
	s->state = 2;
	*o = s;
	L("[aaudio] open fmt %d ch %d rate %d cap %d fpc %d\n", s->fmt, s->ch, s->rate, s->cap, s->fpc);
	return 0;
}

static void *run(void *x)
{
	S *s = x;
	int n = s->fpc ? s->fpc : s->rate / 500;
	void *b = calloc(n, s->ch * 4);
	s->state = 4;
	int k = 0;
	while (s->state == 4)
	{
		if (s->cb)
			s->cb(s, s->ud, b, n);
		s->total += n;
		k++;
		if (k == 1 || k == 500)
			L("[aaudio] callback %d done\n", k);
		usleep((long)n * 1000000 / s->rate);
	}
	free(b);
	s->state = 10;
	return 0;
}

int AAudioStream_requestStart(S *s)
{
	L("[aaudio] start\n");
	s->state = 3;
	pthread_create(&s->t, 0, run, s);
	return 0;
}

int AAudioStream_requestStop(S *s)
{
	L("[aaudio] stop\n");
	if (s->state == 4 || s->state == 3)
	{
		s->state = 9;
		void *r;
		pthread_join(s->t, &r);
	}
	return 0;
}

int AAudioStream_requestPause(S *s)
{
	return AAudioStream_requestStop(s);
}

int AAudioStream_close(S *s)
{
	AAudioStream_requestStop(s);
	return 0;
}

int AAudioStream_getState(S *s)
{
	return s->state;
}

int AAudioStream_waitForStateChange(S *s, int in, int *n, int64_t t)
{
	for (int i = 0; i < 1000 && s->state == in; i++)
		usleep(1000);
	if (n)
		*n = s->state;
	return 0;
}

int AAudioStream_getFormat(S *s)
{
	return s->fmt;
}

int AAudioStream_getChannelCount(S *s)
{
	return s->ch;
}

int AAudioStream_getSampleRate(S *s)
{
	return s->rate;
}

int AAudioStream_getBufferCapacityInFrames(S *s)
{
	return s->cap;
}

int AAudioStream_getFramesPerDataCallback(S *s)
{
	return s->fpc;
}

int AAudioStream_getFramesPerBurst(S *s)
{
	return 96;
}

int AAudioStream_getDeviceId(S *s)
{
	return 1;
}

const char *AAudio_convertResultToText(int result)
{
	return result == 0 ? "AAUDIO_OK" : "AAUDIO_ERROR";
}

const char *AAudio_convertStreamStateToText(int state)
{
	return state == 4 ? "AAUDIO_STREAM_STATE_STARTED" : "AAUDIO_STREAM_STATE_OTHER";
}

int AAudioStream_setBufferSizeInFrames(S *s, int32_t frames)
{
	return frames < s->cap ? frames : s->cap;
}

int AAudioStream_getBufferSizeInFrames(S *s)
{
	return s->cap;
}

int AAudioStream_getXRunCount(S *s)
{
	return 0;
}

int64_t AAudioStream_getFramesWritten(S *s)
{
	return s->total;
}

int64_t AAudioStream_getFramesRead(S *s)
{
	return s->total;
}

int AAudioStream_getTimestamp(S *s, int clock, int64_t *frames, int64_t *nanoseconds)
{
	int64_t now[2];
	clock_gettime(clock, now);
	*frames = s->total;
	*nanoseconds = now[0] * 1000000000 + now[1];
	return 0;
}
