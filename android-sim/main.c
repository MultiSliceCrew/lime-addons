#include "bionic.h"
#include <jni.h>

typedef struct Obj
{
	int magic;
	int kind;
	char *name;
	char *str;
	int len;
	void *data;
} Obj;

typedef struct
{
	char *cls;
	char *name;
	char *sig;
	int st;
} M;

static JavaVM vm;
static JNIEnv envp;
static const char *DATA;
static const char *PACKAGE;
static const char *APK;
static int quiet;

static Obj *mk(int kind, const char *name, const char *s)
{
	Obj *o = calloc(1, sizeof(Obj));
	o->magic = 0x0b1ec7;
	o->kind = kind;
	o->name = strdup(name ? name : "?");
	if (s)
	{
		o->str = strdup(s);
		o->len = strlen(s);
	}
	return o;
}

static int isobj(void *p)
{
	return p && ((Obj *)p)->magic == 0x0b1ec7;
}

static const char *nm(void *o)
{
	return isobj(o) ? ((Obj *)o)->name : (o ? "BAD" : "null");
}

static jclass FindClass(JNIEnv *e, const char *n)
{
	if (!quiet)
		L("[jni %d] FindClass %s\n", gettid(), n);
	return (jclass)mk(1, n, 0);
}

static jmethodID gm(jclass c, const char *n, const char *s, int st)
{
	M *m = calloc(1, sizeof(M));
	m->cls = strdup(nm(c));
	m->name = strdup(n);
	m->sig = strdup(s);
	m->st = st;
	return (jmethodID)m;
}

static jmethodID GetMethodID(JNIEnv *e, jclass c, const char *n, const char *s)
{
	return gm(c, n, s, 0);
}

static jmethodID GetStaticMethodID(JNIEnv *e, jclass c, const char *n, const char *s)
{
	return gm(c, n, s, 1);
}

static jobject NewGlobalRef(JNIEnv *e, jobject o)
{
	return o;
}

static void DeleteRef(JNIEnv *e, jobject o)
{
}

static jstring NewStringUTF(JNIEnv *e, const char *s)
{
	return s ? (jstring)mk(2, "java/lang/String", s) : 0;
}

static const char *GetStringUTFChars(JNIEnv *e, jstring s, jboolean *c)
{
	if (c)
		*c = 0;
	if (!isobj(s))
	{
		L("GetStringUTFChars on %p\n", s);
		return "";
	}
	return ((Obj *)s)->str ? ((Obj *)s)->str : "";
}

static void ReleaseStringUTFChars(JNIEnv *e, jstring s, const char *c)
{
}

static jsize GetStringUTFLength(JNIEnv *e, jstring s)
{
	return isobj(s) ? ((Obj *)s)->len : 0;
}

static jsize GetStringLength(JNIEnv *e, jstring s)
{
	return isobj(s) ? ((Obj *)s)->len : 0;
}

static jsize GetArrayLength(JNIEnv *e, jarray a)
{
	return isobj(a) ? ((Obj *)a)->len : 0;
}

static jclass GetObjectClass(JNIEnv *e, jobject o)
{
	return (jclass)mk(1, nm(o), 0);
}

static jclass GetSuperclass(JNIEnv *e, jclass o)
{
	return 0;
}

static jthrowable ExceptionOccurred(JNIEnv *e)
{
	return 0;
}

static void ExceptionClear(JNIEnv *e)
{
}

static void ExceptionDescribe(JNIEnv *e)
{
}

static jboolean ExceptionCheck(JNIEnv *e)
{
	return 0;
}

static jint PushLocalFrame(JNIEnv *e, jint n)
{
	return 0;
}

static jobject PopLocalFrame(JNIEnv *e, jobject o)
{
	return o;
}

static jint EnsureLocalCapacity(JNIEnv *e, jint n)
{
	return 0;
}

static jint GetVersion(JNIEnv *e)
{
	return 0x10006;
}

static jint GetJavaVM(JNIEnv *e, JavaVM **v)
{
	*v = &vm;
	return 0;
}

static jboolean IsSameObject(JNIEnv *e, jobject a, jobject b)
{
	return a == b;
}

static jboolean IsInstanceOf(JNIEnv *e, jobject a, jclass b)
{
	return !strcmp(nm(a), nm(b));
}

static jint RegisterNatives(JNIEnv *e, jclass c, const JNINativeMethod *m, jint n)
{
	return 0;
}

static jobjectRefType GetObjectRefType(JNIEnv *e, jobject o)
{
	return JNIGlobalRefType;
}

static void say(M *m, const char *r)
{
	if (!quiet)
		L("[jni %d] %s.%s%s -> %s\n", gettid(), m->cls, m->name, m->sig, r);
}

static jobject callO(M *m)
{
	const char *r = strrchr(m->sig, ')') + 1;
	const char *n = m->name;
	char b[256];
	if (!strcmp(r, "Ljava/lang/String;"))
	{
		const char *v = "";
		if (!strcmp(n, "getCanonicalPath") || !strcmp(n, "getAbsolutePath") || !strcmp(n, "getPath"))
		{
			v = DATA;
		}
		else if (!strcmp(n, "getPackageName"))
			v = PACKAGE;
		else if (strstr(n, "ocale"))
			v = "pt_BR";
		else if (!strcmp(n, "getPackageResourcePath"))
			v = APK;
		else if (strstr(n, "Dir") || strstr(n, "Path") || strstr(n, "Storage"))
			v = DATA;
		else if (!strcmp(n, "getDeviceFormFactor"))
			v = "tablet";
		say(m, v);
		return (jobject)mk(2, "java/lang/String", v);
	}
	if (r[0] == '[')
	{
		say(m, "empty array");
		return (jobject)mk(3, r, 0);
	}
	if (r[0] == 'L')
	{
		snprintf(b, 256, "%s", r + 1);
		char *q = strchr(b, ';');
		if (q)
			*q = 0;
		say(m, b);
		return (jobject)mk(4, b, 0);
	}
	say(m, "obj?");
	return 0;
}

static jlong callI(M *m)
{
	long v = 0;
	const char *n = m->name;
	if (!strcmp(n, "isTablet"))
		v = 1;
	else if (strstr(n, "getSdk") || strstr(n, "SDK"))
		v = 33;
	char b[32];
	snprintf(b, 32, "%ld", v);
	say(m, b);
	return v;
}

#define F(N, T, X)                                                                                                                         \
	static T Call##N(JNIEnv *e, jobject o, jmethodID m, ...)                                                                               \
	{                                                                                                                                      \
		return X;                                                                                                                          \
	}                                                                                                                                      \
	static T Call##N##V(JNIEnv *e, jobject o, jmethodID m, va_list a)                                                                      \
	{                                                                                                                                      \
		return X;                                                                                                                          \
	}                                                                                                                                      \
	static T Call##N##A(JNIEnv *e, jobject o, jmethodID m, const jvalue *a)                                                                \
	{                                                                                                                                      \
		return X;                                                                                                                          \
	}

F(Object, jobject, callO((M *)m))

F(Boolean, jboolean, callI((M *)m))
F(Byte, jbyte, callI((M *)m)) F(Char, jchar, callI((M *)m)) F(Short, jshort, callI((M *)m)) F(Int, jint, callI((M *)m))
	F(Long, jlong, callI((M *)m)) F(Float, jfloat, callI((M *)m)) F(Double, jdouble, callI((M *)m))
		F(Void, void, (void)callI((M *)m)) static jobject newo(jclass c, M *m)
{
	say(m, "new");
	return (jobject)mk(4, nm(c), 0);
}

static jobject NewObject(JNIEnv *e, jclass c, jmethodID m, ...)
{
	return newo(c, (M *)m);
}

static jobject NewObjectV(JNIEnv *e, jclass c, jmethodID m, va_list a)
{
	return newo(c, (M *)m);
}

static jobject NewObjectA(JNIEnv *e, jclass c, jmethodID m, const jvalue *a)
{
	return newo(c, (M *)m);
}

static jfieldID GetFieldID(JNIEnv *e, jclass c, const char *n, const char *s)
{
	return (jfieldID)gm(c, n, s, 0);
}

static jobject fO(JNIEnv *e, jobject o, jfieldID f)
{
	M *m = (M *)f;
	if (!strcmp(m->sig, "Ljava/lang/String;"))
	{
		say(m, "field str");
		return strstr(m->cls, "os/Build") ? (jobject)mk(2, "java/lang/String", "samsung") : 0;
	}
	say(m, "field obj");
	return (jobject)mk(4, "java/lang/Object", 0);
}

static jint fI(JNIEnv *e, jobject o, jfieldID f)
{
	M *m = (M *)f;
	int v = !strcmp(m->name, "SDK_INT") ? 33 : 0;
	say(m, v ? "33" : "0");
	return v;
}

static jlong fJ(JNIEnv *e, jobject o, jfieldID f)
{
	return 0;
}

static jfloat fF(JNIEnv *e, jobject o, jfieldID f)
{
	return 1;
}

static jdouble fD(JNIEnv *e, jobject o, jfieldID f)
{
	return 1;
}

static jobjectArray NewObjectArray(JNIEnv *e, jsize n, jclass c, jobject i)
{
	Obj *o = mk(3, nm(c), 0);
	o->len = n;
	o->data = calloc(n + 1, 8);
	for (int k = 0; k < n; k++)
		((void **)o->data)[k] = i;
	return (jobjectArray)o;
}

static jobject GetObjectArrayElement(JNIEnv *e, jobjectArray a, jsize i)
{
	Obj *o = (Obj *)a;
	return isobj(o) && o->data ? ((jobject *)o->data)[i] : 0;
}

static void SetObjectArrayElement(JNIEnv *e, jobjectArray a, jsize i, jobject v)
{
	Obj *o = (Obj *)a;
	if (o->data)
		((jobject *)o->data)[i] = v;
}

static void *newArr(int n, int sz)
{
	Obj *o = mk(3, "[prim", 0);
	o->len = n;
	o->data = calloc(n + 1, sz);
	return o;
}

static jarray NA1(JNIEnv *e, jsize n)
{
	return newArr(n, 1);
}

static jarray NA2(JNIEnv *e, jsize n)
{
	return newArr(n, 2);
}

static jarray NA4(JNIEnv *e, jsize n)
{
	return newArr(n, 4);
}

static jarray NA8(JNIEnv *e, jsize n)
{
	return newArr(n, 8);
}

static void *GetEl(JNIEnv *e, jarray a, jboolean *c)
{
	if (c)
		*c = 0;
	Obj *o = (Obj *)a;
	if (!o->data)
		o->data = calloc(1, 16);
	return o->data;
}

static void RelEl(JNIEnv *e, jarray a, void *p, jint m)
{
}

#define R(N, S)                                                                                                                            \
	static void Get##N(JNIEnv *e, jarray a, jsize s, jsize l, void *b)                                                                     \
	{                                                                                                                                      \
		memcpy(b, (char *)((Obj *)a)->data + s * S, l * S);                                                                                \
	}                                                                                                                                      \
	static void Set##N(JNIEnv *e, jarray a, jsize s, jsize l, const void *b)                                                               \
	{                                                                                                                                      \
		memcpy((char *)((Obj *)a)->data + s * S, b, l * S);                                                                                \
	}

R(R1, 1) R(R2, 2) R(R4, 4) R(R8, 8) static jint AttachCurrentThread(JavaVM *v, void **e, void *a)
{
	*e = &envp;
	return 0;
}

static jint DetachCurrentThread(JavaVM *v)
{
	return 0;
}

static jint GetEnv(JavaVM *v, void **e, jint ver)
{
	*e = &envp;
	return 0;
}

static jint DestroyJavaVM(JavaVM *v)
{
	return 0;
}
static struct JNINativeInterface_ T;
static struct JNIInvokeInterface_ VT;

static long bad(void)
{
	void *ra = __builtin_return_address(0);
	L("UNIMPLEMENTED JNI FUNCTION called from %p\n", ra);
	return 0;
}

static void fill(void)
{
	void **t = (void **)&T;
	for (int i = 0; i < sizeof(T) / 8; i++)
		t[i] = (void *)bad;
#define S(x) T.x = (void *)x
	S(FindClass);
	S(GetMethodID);
	S(GetStaticMethodID);
	S(NewGlobalRef);
	T.NewLocalRef = (void *)NewGlobalRef;
	T.NewWeakGlobalRef = (void *)NewGlobalRef;
	T.DeleteGlobalRef = T.DeleteLocalRef = (void *)DeleteRef;
	T.DeleteWeakGlobalRef = (void *)DeleteRef;
	S(NewStringUTF);
	S(GetStringUTFChars);
	S(ReleaseStringUTFChars);
	S(GetStringUTFLength);
	S(GetStringLength);
	S(GetArrayLength);
	S(GetObjectClass);
	S(GetSuperclass);
	S(ExceptionOccurred);
	S(ExceptionClear);
	S(ExceptionDescribe);
	S(ExceptionCheck);
	S(PushLocalFrame);
	S(PopLocalFrame);
	S(EnsureLocalCapacity);
	S(GetVersion);
	S(GetJavaVM);
	S(IsSameObject);
	S(IsInstanceOf);
	S(RegisterNatives);
	S(GetObjectRefType);
	S(NewObject);
	S(NewObjectV);
	S(NewObjectA);
#define C(N)                                                                                                                               \
	T.Call##N##Method = (void *)Call##N;                                                                                                   \
	T.Call##N##MethodV = (void *)Call##N##V;                                                                                               \
	T.Call##N##MethodA = (void *)Call##N##A;                                                                                               \
	T.CallStatic##N##Method = (void *)Call##N;                                                                                             \
	T.CallStatic##N##MethodV = (void *)Call##N##V;                                                                                         \
	T.CallStatic##N##MethodA = (void *)Call##N##A;
	C(Object)
	C(Boolean) C(Byte) C(Char) C(Short) C(Int) C(Long) C(Float) C(Double) C(Void) T.GetFieldID = T.GetStaticFieldID = (void *)GetFieldID;
	T.GetObjectField = T.GetStaticObjectField = (void *)fO;
	T.GetIntField = T.GetStaticIntField = (void *)fI;
	T.GetBooleanField = T.GetStaticBooleanField = (void *)fI;
	T.GetLongField = T.GetStaticLongField = (void *)fJ;
	T.GetFloatField = T.GetStaticFloatField = (void *)fF;
	T.GetDoubleField = T.GetStaticDoubleField = (void *)fD;
	S(NewObjectArray);
	S(GetObjectArrayElement);
	S(SetObjectArrayElement);
	T.NewByteArray = (void *)NA1;
	T.NewBooleanArray = (void *)NA1;
	T.NewShortArray = (void *)NA2;
	T.NewCharArray = (void *)NA2;
	T.NewIntArray = (void *)NA4;
	T.NewFloatArray = (void *)NA4;
	T.NewLongArray = (void *)NA8;
	T.NewDoubleArray = (void *)NA8;
	T.GetByteArrayElements = (void *)GetEl;
	T.GetBooleanArrayElements = (void *)GetEl;
	T.GetShortArrayElements = (void *)GetEl;
	T.GetIntArrayElements = (void *)GetEl;
	T.GetFloatArrayElements = (void *)GetEl;
	T.GetLongArrayElements = (void *)GetEl;
	T.GetDoubleArrayElements = (void *)GetEl;
	T.GetPrimitiveArrayCritical = (void *)GetEl;
	T.ReleaseByteArrayElements = (void *)RelEl;
	T.ReleaseBooleanArrayElements = (void *)RelEl;
	T.ReleaseShortArrayElements = (void *)RelEl;
	T.ReleaseIntArrayElements = (void *)RelEl;
	T.ReleaseFloatArrayElements = (void *)RelEl;
	T.ReleaseLongArrayElements = (void *)RelEl;
	T.ReleaseDoubleArrayElements = (void *)RelEl;
	T.ReleasePrimitiveArrayCritical = (void *)RelEl;
	T.GetByteArrayRegion = (void *)GetR1;
	T.SetByteArrayRegion = (void *)SetR1;
	T.GetBooleanArrayRegion = (void *)GetR1;
	T.SetBooleanArrayRegion = (void *)SetR1;
	T.GetShortArrayRegion = (void *)GetR2;
	T.SetShortArrayRegion = (void *)SetR2;
	T.GetIntArrayRegion = (void *)GetR4;
	T.SetIntArrayRegion = (void *)SetR4;
	T.GetFloatArrayRegion = (void *)GetR4;
	T.SetFloatArrayRegion = (void *)SetR4;
	T.GetLongArrayRegion = (void *)GetR8;
	T.SetLongArrayRegion = (void *)SetR8;
	T.GetDoubleArrayRegion = (void *)GetR8;
	T.SetDoubleArrayRegion = (void *)SetR8;
	envp = &T;
	VT.AttachCurrentThread = (void *)AttachCurrentThread;
	VT.AttachCurrentThreadAsDaemon = (void *)AttachCurrentThread;
	VT.DetachCurrentThread = (void *)DetachCurrentThread;
	VT.GetEnv = (void *)GetEnv;
	VT.DestroyJavaVM = (void *)DestroyJavaVM;
	vm = &VT;
}

struct ksa
{
	void (*h)(int, void *, void *);
	unsigned long flags;
	void *rest;
	unsigned long mask;
};

struct sa
{
	int flags;
	void *h;
	unsigned long mask;
	void *rest;
};

int sigaction(int, const struct sa *, struct sa *);
int sigaltstack(void *, void *);

static void where(const char *t, uint64_t a)
{
	Dl_info i = {0};
	if (dladdr((void *)a, &i) && i.dli_fname)
	{
		const char *f = strrchr(i.dli_fname, '/');
		L("  %s %s+0x%lx %s\n", t, f ? f + 1 : i.dli_fname, (unsigned long)(a - (uint64_t)i.dli_fbase), i.dli_sname ? i.dli_sname : "");
	}
	else
		L("  %s 0x%lx\n", t, (unsigned long)a);
}

static void onsig(int s, void *si, void *uc)
{
	uint64_t *c = (uint64_t *)((char *)uc + 176);
	uint64_t *r = c + 1;
	L("\n**** SIGNAL %d thread %d addr %p code %d\n", s, gettid(), *(void **)((char *)si + 16), ((int *)si)[2]);
	where("pc", r[32]);
	where("lr", r[30]);
	uint64_t fp = r[29];
	for (int i = 0; i < 29; i++)
		if (i < 20)
			L(" x%d=%lx", i, r[i]);
	L(" sp=%lx\n", r[31]);
	for (int i = 0; i < 60 && fp > 0x1000 && !(fp & 7); i++)
	{
		uint64_t n = ((uint64_t *)fp)[0], lr = ((uint64_t *)fp)[1];
		where("fr", lr);
		if (n <= fp)
			break;
		fp = n;
	}
	_exit(99);
}

static void *H;

static void *sym(const char *n)
{
	void *p = dlsym(H, n);
	if (!p)
		L("no symbol %s\n", n);
	return p;
}

#define A(n) ((void (*)(JNIEnv *, jclass, ...))sym("Java_org_libsdl_app_SDLActivity_" n))

static void *sdlthread(void *x)
{
	L("== nativeRunMain\n");
	jclass c = (jclass)mk(1, "org/libsdl/app/SDLActivity", 0);
	A("nativeInitMainThread")(&envp, c);
	int r = ((int (*)(JNIEnv *, jclass, jstring, jstring, jobject))sym("Java_org_libsdl_app_SDLActivity_nativeRunMain"))(
		&envp, c, (jstring)mk(2, "java/lang/String", "libApplicationMain.so"), (jstring)mk(2, "java/lang/String", "hxcpp_main"),
		NewObjectArray(&envp, 0, (jclass)mk(1, "java/lang/String", 0), 0));
	L("== nativeRunMain returned %d\n", r);
	_exit(r ? 98 : 0);
	return 0;
}

static char alt[262144];

int __system_property_get(const char *name, char *value)
{
	static const char *properties[][2] = {
		{"ro.build.version.sdk", "33"},		{"ro.build.version.release", "13"},			{"ro.build.version.codename", "REL"},
		{"ro.product.model", "Simulator"},	{"ro.product.manufacturer", "lime-addons"}, {"ro.product.brand", "lime-addons"},
		{"ro.product.cpu.abi", "arm64-v8a"}};
	*value = 0;
	for (int i = 0; i < sizeof(properties) / sizeof(properties[0]); i++)
	{
		if (!strcmp(name, properties[i][0]))
		{
			snprintf(value, 92, "%s", properties[i][1]);
			return strlen(value);
		}
	}
	return 0;
}

int main(int argc, char **argv)
{
	struct sa a;
	memset(&a, 0, sizeof a);
	a.flags = 4 | 0x08000000;
	a.h = (void *)onsig;
	if (!getenv("NOSIG"))
	{
		int ss[] = {11, 7, 4, 6, 8, 5};

		struct
		{
			void *sp;
			int fl;
			size_t sz;
		} st = {alt, 0, sizeof alt};

		sigaltstack(&st, 0);
		for (int i = 0; i < 6; i++)
			sigaction(ss[i], &a, 0);
	}
	quiet = getenv("SIM_VERBOSE") == 0;
	DATA = getenv("SIM_DATA");
	PACKAGE = getenv("SIM_PACKAGE");
	APK = getenv("SIM_APK");
	if (!DATA)
		DATA = "/data";
	if (!PACKAGE)
		PACKAGE = "app";
	if (!APK)
		APK = "";
	fill();
	const char *libs[] = {"liblime.so", "libApplicationMain.so"};
	for (int i = 0; i < 2; i++)
	{
		void *h = dlopen(libs[i], 2);
		if (!h)
		{
			L("dlopen %s FAILED: %s\n", libs[i], dlerror());
			return 1;
		}
		L("loaded %s\n", libs[i]);
		if (i == 0)
			H = h;
		void *on = dlsym(h, "JNI_OnLoad");
		if (on && i == 0)
			L("JNI_OnLoad %x\n", ((jint (*)(JavaVM *, void *))on)(&vm, 0));
	}
	if (argc > 1)
		return 0;
	jclass c = (jclass)mk(1, "org/libsdl/app/SDLActivity", 0);
	A("nativeSetupJNI")(&envp, c);
	{
		void *p;
		if ((p = dlsym(H, "Java_org_libsdl_app_SDLAudioManager_nativeSetupJNI")))
			((void (*)(JNIEnv *, jclass))p)(&envp, (jclass)mk(1, "org/libsdl/app/SDLAudioManager", 0));
		if ((p = sym("Java_org_libsdl_app_SDLControllerManager_nativeSetupJNI")))
			((void (*)(JNIEnv *, jclass))p)(&envp, (jclass)mk(1, "org/libsdl/app/SDLControllerManager", 0));
	}
	A("nativeSetNaturalOrientation")(&envp, c, 1);
	A("onNativeRotationChanged")(&envp, c, 0);
	A("onNativeDarkModeChanged")(&envp, c, 1);
	A("onNativeSurfaceCreated")(&envp, c);
	((void (*)(JNIEnv *, jclass, jint, jint, jint, jint, jfloat, jfloat))sym("Java_org_libsdl_app_SDLActivity_nativeSetScreenResolution"))(
		&envp, c, 2304, 1440, 2304, 1440, 2.0f, 120.0f);
	A("onNativeResize")(&envp, c);
	A("onNativeSurfaceChanged")(&envp, c);
	pthread_t t;
	pthread_attr_t at;
	pthread_create(&t, 0, sdlthread, 0);
	usleep(50000);
	A("nativeResume")(&envp, c);
	A("nativeFocusChanged")(&envp, c, 1);
	{
		char *tp = getenv("SIM_TAPS");
		int now = 0;
		while (tp && *tp)
		{
			int v[3] = {0};
			for (int k = 0; k < 3; k++)
			{
				v[k] = atoi(tp);
				while (*tp && *tp != ',' && *tp != ';')
					tp++;
				if (*tp == ',' || (*tp == ';' && k == 2))
					tp++;
			}
			if (v[0] > now)
			{
				usleep((v[0] - now) * 1000000);
				now = v[0];
			}
			L("== tap %d %d at %d s\n", v[1], v[2], now);
			void (*tf)(JNIEnv *, jclass, jint, jint, jint, jfloat, jfloat, jfloat) = sym("Java_org_libsdl_app_SDLActivity_onNativeTouch");
			float x = v[1] / 2304.0f, y = v[2] / 1440.0f;
			tf(&envp, c, 5, 0, 0, x, y, 1);
			usleep(120000);
			tf(&envp, c, 5, 0, 1, x, y, 0);
		}
	}
	int secs = getenv("SIM_SECONDS") ? atoi(getenv("SIM_SECONDS")) : 60;
	for (int i = 0; i < secs * 10; i++)
		usleep(100000);
	L("== still alive after %d s\n", secs);
	_exit(0);
}
