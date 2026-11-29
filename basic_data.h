#ifndef _BASIC_DATA_H_
#define _BASIC_DATA_H_

#define MAX_TASK 8
#define MAX_FREE_TASK 24

#define MAX_EVENT MAX_TASK + MAX_FREE_TASK

/* Error code definition of ERR_CODE */
typedef signed int ERR_CODE;
#define NO_ERR 0
#define NO_MORE_TASK 1
#define EVENT_TIMEOUT 2
#define TRY_TO_WRONG_REL 3
#define NOT_OWNER 4
#define REQUEST_DEATH 5
#define INVALID_PRIORITY 6

#define TIME_TO_RUN 100;

#define PLEASE_KILL_IT 1
#define NO_MORE_EVENT NULL

#define EVENT_SEMA	1
#define EVENT_MUTEX	2

#define OSSTACK int
/*
 *  * actuall memory area from end of setup.asm to 0x9f800 is not used.(it is free)
 *   * I think this area is too small to use stack or kernel area for the future development.
 *    */

#define IDT_ADDR 0x9f800
#define IDTS_INDEX 0x18 // bytes offset of interrupt descriptor table
#ifdef kernel_debug
#define OS_STACK_SIZE 4096 /* bytes per host stack */
#else
#define OS_STACK_SIZE 256 /* bytes per kernel stack */
#endif

#define OS_Idle_Stack  (int *)(0x100000 + (MAX_TASK + MAX_FREE_TASK) * OS_STACK_SIZE)

#if OS_TASKS > 0
        #define OS_STACK0 (int*)0x100000
#endif

#if OS_TASKS > 1
        #define OS_STACK1 (int*)0x100100
#endif

#if OS_TASKS > 2
        #define OS_STACK2 (int*)0x100200
#endif

#if OS_TASKS > 3
        #define OS_STACK3 (int*)0x100300
#endif

#if OS_TASKS > 4
        #define OS_STACK4 (int*)0x100400
#endif

#if OS_TASKS > 5
        #define OS_STACK5 (int*)0x100500
#endif

#if OS_TASKS > 6
        #define OS_STACK6 (int*)0x100600
#endif

#if OS_TASKS > 7
        #define OS_STACK7 (int*)0x100700
#endif

#if OS_TASKS > 8
        #define OS_STACK8 (int*)0x100800
#endif

typedef struct __task task;
typedef struct _event_s event_s;
typedef struct _idt_desc idt_desc;

/* type definition for event */
struct _event_s{
//	unsigned short e_magic;
	unsigned short e_type;
	unsigned short e_ori_count;
	unsigned short e_count;
	task* e_creator;
	task* e_owner;
	event_s *next;
	event_s *prev;
	unsigned char e_kill_request;
	/* waiting list for event */
	task* e_event_wait[MAX_TASK];
	unsigned char e_wait_bitmap;
};
event_s _free_event[MAX_EVENT] = {0};
event_s* free_event;
event_s* using_event;

struct __task{
        OSSTACK *tos;
        unsigned int t_timer_count;
        unsigned int t_sta_id;
        unsigned int t_dyn_id;
        void (*t_func)(void* args);
        struct __task *next;
        struct __task *prev;
	/* Eventlist  created by me */
};

struct _idt_desc{
        unsigned short ihandler_low;
        unsigned short cs;
        unsigned char no_use;
        unsigned char type;
        unsigned short ihandler_high;
};

/* ready task bitmap table */
unsigned char t_rdy_bitmap = 0;

/* current running task (the highest priority)*/
task* t_pcrn;

/* ready table */
task* t_rdy_list[MAX_TASK] = {0};

/* end node table */
task* t_rdy_list_end[MAX_TASK] = {0};

/* task list waiting for disk read completion */
task* t_rdisk_wait[MAX_TASK] = {0};

/* task list waiting for disk write completion */
task* t_wdisk_wait[MAX_TASK] = {0};

/* spare task table */
task t_empty_list[MAX_FREE_TASK + MAX_TASK]={0};

/* list head to spare task table */
task *t_empty_head  = &t_empty_list[0];

int bit_index[8] ={1, 2, 4, 8, 16, 32, 64, 128};

short int const map_table[] = {
        0,0,1,0,2,0,1,0,3,0,1,0,2,0,1,0,
        4,0,1,0,2,0,1,0,3,0,1,0,2,0,1,0,
        5,0,1,0,2,0,1,0,3,0,1,0,2,0,1,0,
        4,0,1,0,2,0,1,0,3,0,1,0,2,0,1,0,
        6,0,1,0,2,0,1,0,3,0,1,0,2,0,1,0,
	4,0,1,0,2,0,1,0,3,0,1,0,2,0,1,0,
        5,0,1,0,2,0,1,0,3,0,1,0,2,0,1,0,
        4,0,1,0,2,0,1,0,3,0,1,0,2,0,1,0,
        7,0,1,0,2,0,1,0,3,0,1,0,2,0,1,0,
        4,0,1,0,2,0,1,0,3,0,1,0,2,0,1,0,
        5,0,1,0,2,0,1,0,3,0,1,0,2,0,1,0,
        4,0,1,0,2,0,1,0,3,0,1,0,2,0,1,0,
        6,0,1,0,2,0,1,0,3,0,1,0,2,0,1,0,
        4,0,1,0,2,0,1,0,3,0,1,0,2,0,1,0,
        5,0,1,0,2,0,1,0,3,0,1,0,2,0,1,0,
        4,0,1,0,2,0,1,0,3,0,1,0,2,0,1,0
};
#endif

