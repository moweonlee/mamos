#ifndef _MAMOS_H_
#define _MAMOS_H_
#define no_func()\
        printf("DEBUG MESSAGE: Function is not implemented \n");

#define prn_errcode(args)\
        {       fprintf(stderr, "%s", args);\
                exit(1);\
        }
#ifndef kernel_debug
	#ifdef x86
	        #define INTERRUPT_OFF()\
	                __asm("pushf");\
	                __asm("cli");
	
	        #define INTERRUPT_ON()\
	                __asm("popf");
	#elif arm
	        #define INTERRUPT_ON()\
	                no_func();
	
	        #define INTERRUPT_OFF()\
	                no_func();
	#endif
#else
	#define INTERRUPT_OFF()\
		return;
	#define INTERRUPT_ON()\
		return;
#endif


void dump_task_bitmap(void);
void sp_dump(void);
void run_idle(void);
ERR_CODE make_task(unsigned int, void *, OSSTACK *bos);
void initOS(void);
void initEvent(void);
void OS_sched(void);
void file_read();
void switch_task(void);
void _switch_task(void);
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

