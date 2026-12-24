typedef void (*fn)(void);
int main(int, char **, char **);
extern void __libc_init(void *, void *, int (*)(int, char **, char **), void *);
__attribute__((section(".preinit_array"), used)) fn pre = (fn)-1;
__attribute__((section(".init_array.0"), used)) fn ini = (fn)-1;
__attribute__((section(".fini_array.0"), used)) fn fin = (fn)-1;
static fn z[2] = {(fn)-1, 0};

struct s
{
	fn *a, *b, *c;
};

__attribute__((used)) void start_c(void *sp)
{
	struct s st = {z, z, z};
	__libc_init(sp, 0, main, &st);
}

__asm__(".globl _start\n_start:\n mov x0,sp\n mov x29,xzr\n mov x30,xzr\n b start_c\n");
