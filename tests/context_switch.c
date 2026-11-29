#define main mamos_debug_main
#include "../mamos.c"
#undef main

static event_s gate;
static unsigned int switches;
static OSSTACK first_stack[OS_STACK_SIZE / sizeof(OSSTACK)];
static OSSTACK second_stack[OS_STACK_SIZE / sizeof(OSSTACK)];
static OSSTACK waker_stack[OS_STACK_SIZE / sizeof(OSSTACK)];

static void check(int condition)
{
	if (!condition)
		exit(2);
}

static void alternate(unsigned int turn, OSSTACK *stack)
{
	volatile OSSTACK marker = 123 + turn;
	unsigned long address = (unsigned long)&marker;
	unsigned long base = (unsigned long)stack;

	check(address >= base && address < base + OS_STACK_SIZE);
	for (unsigned int i = 0; i < 1000; ++i) {
		check(switches++ == i * 2 + turn);
		t_pcrn->t_timer_count = 1;
		isr_rtc();
		check(marker == 123 + turn);
	}
}

static void first(void *args)
{
	(void)args;
	alternate(0, first_stack);
	check(switches == 2000);
	check(try_sema(&gate) == NO_ERR);
	check(switches == 2001);
	++switches;
}

static void second(void *args)
{
	(void)args;
	alternate(1, second_stack);
}

static void waker(void *args)
{
	(void)args;
	check(switches == 2000);
	++switches;
	check(rel_sema(&gate) == NO_ERR);
	check(switches == 2002);
	check(gate.e_wait_bitmap == 0);
	exit(0);
}

static void unexpected_idle(void *args)
{
	(void)args;
	exit(5);
}

void test_start(void)
{
	initOS();
	t_rdy_list[MAX_TASK - 1]->t_func = unexpected_idle;
	gate.e_type = EVENT_SEMA;
	check(make_task(MAX_TASK, first, first_stack) == INVALID_PRIORITY);
	check(make_task(1, first, first_stack) == NO_ERR);
	check(make_task(1, second, second_stack) == NO_ERR);
	check(make_task(2, waker, waker_stack) == NO_ERR);
	OS_start();
	exit(3);
}
