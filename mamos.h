#ifndef _MAMOS_H_
#define _MAMOS_H_
#define no_func()\
        printf("DEBUG MESSAGE: Function is not implemented \n");

#define prn_errcode(args)\
        {       fprintf(stderr, "%s", args);\
                exit(1);\
        }
#ifdef kernel_debug
#define INTERRUPT_OFF() ((void)0)
#define INTERRUPT_ON() ((void)0)
#define INTERRUPT_ENABLE() ((void)0)
#elif defined(x86)
static inline unsigned long interrupt_save(void)
{
	unsigned long flags;
	__asm__ volatile ("pushfl; popl %0; cli" : "=r"(flags) : : "memory", "cc");
	return flags;
}

#define INTERRUPT_OFF() unsigned long interrupt_flags = interrupt_save()
#define INTERRUPT_ON() \
	__asm__ volatile ("pushl %0; popfl" : : "r"(interrupt_flags) : "memory", "cc")
#define INTERRUPT_ENABLE() __asm__ volatile ("sti" : : : "memory")
#endif

void dump_task_bitmap(void);
void sp_dump(void);
void run_idle(void);
ERR_CODE make_task(unsigned int, void (*entry)(void *), OSSTACK *bos);
void initOS(void);
void initEvent(void);
void OS_sched(void);
void file_read();
void switch_task(void);
void* get_cur_sp(void);
void set_sp(void*);
void enable_interrupt(void);
void put_idt(int num, void *ihandler, unsigned char type);

/* mutex function  */
event_s* make_sema(int _count);
ERR_CODE kill_sema(event_s* _event);
ERR_CODE try_sema(event_s* _event);
ERR_CODE rel_sema(event_s* _event);

event_s* make_mutex(void);
ERR_CODE kill_mutex(event_s* _event);
ERR_CODE try_mutex(event_s* _event);
ERR_CODE rel_mutex(event_s* _event);

void kill_event(event_s* _event);

void call_mutex_killer(event_s* _mutex);

#endif

