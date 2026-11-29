#include<stdio.h>
#include<stdlib.h>
#include "basic_data.h"
#include "mamos.h"
#include "asm_link.c"

#ifdef kernel_debug
static OSSTACK debug_stacks[10][OS_STACK_SIZE / sizeof(OSSTACK)];
#endif

/* Debugging function */
void dump_task_bitmap(){
	int i = 0;
	printf("prio: 7 6 5 4 3 2 1 0\n");
	printf("      ");
	for(i = 0 ; i < 8 ; i++){
		if(t_rdy_bitmap & bit_index[7-i] )
			printf("1 ");
		else
			printf("0 ");
	}
	printf("\n");
}

/* Use this function to know list structure */
void dump_list(task* _plist[MAX_TASK]){
	int i = 0 ;
	task* _task;
	printf("prio: 0 1 2 3 4 5 6 7\n");
	for(i = 0 ; i < MAX_TASK ; i++){
		_task = _plist[i];
		printf("%d   : ", i);
		while(_task != NULL){
			printf("1 ");
			_task = _task->next;
		}
		printf("\n");
	}
}

/* Called with interrupts disabled after acknowledging the timer interrupt. */
void isr_rtc(){
	event_s* _pusing;
	task** _pwaitlist;
	task* _ptask;
	int i= 0 ;
	int slice_expired = --t_pcrn->t_timer_count == 0;

	if (slice_expired) {
		/* restore t_timer_count as default value */
		t_pcrn->t_timer_count = TIME_TO_RUN;	
	}
	_pusing = using_event;
	while(_pusing != NULL){
		_pwaitlist = _pusing->e_event_wait;
		for(i = 0 ; i < MAX_TASK ; i++){
			_ptask = _pwaitlist[i];
			while(_ptask != NULL){
				task *next_waiter = _ptask->next;
				/* Check if this event waited sufficiently */ 	
				if(--_ptask->t_timer_count==0){

					/* remove this fully-waiting task from event waiting list */
					if(_ptask->prev == NULL){
						_pwaitlist[i] = _ptask->next;
						if (_ptask->next != NULL)
							_ptask->next->prev = NULL;
						else
							_pusing->e_wait_bitmap &= ~bit_index[i];
					}
					else if(_ptask->next != NULL){
						_ptask->next->prev =_ptask->prev;
						_ptask->prev->next =_ptask->next;
					}
					else
						_ptask->prev->next = NULL;	

					/* Enlist this fully-waiting task to ready list */
					_ptask->prev = NULL;
					if(t_rdy_list[_ptask->t_sta_id] == NULL){
						_ptask->next = NULL;
						t_rdy_list[_ptask->t_sta_id] = _ptask;
						t_rdy_list_end[_ptask->t_sta_id] = _ptask;
						t_rdy_bitmap |= bit_index[_ptask->t_sta_id];
					}
					else{
						_ptask->next = t_rdy_list[_ptask->t_sta_id];
						t_rdy_list[_ptask->t_sta_id]->prev = _ptask;
						t_rdy_list[_ptask->t_sta_id] = _ptask;
					}
				}
				_ptask = next_waiter;
			}
		}
		_pusing = _pusing->next;
	}
	if (slice_expired && t_rdy_list[t_pcrn->t_sta_id] != NULL) {
		enqueue_ready(t_pcrn);
		switch_task();
	} else {
		reschedule_if_needed();
	}
}

void enable_interrupt(void){
	/*put_idt(num, fp,type);*/
#ifndef kernel_debug
	extern void _enable_interrupt(void);
	extern void _enable_PIC(void);
	_enable_interrupt();    // register idt
	_enable_PIC();          // unmask proper interrupt, need to be parameterized
#endif
}
/* Interrupt Descriptor */
/*     15       7       0
       |handler offset |
       |handler codeseg|
       |type    unused |
       |handler offset |
       type
       P(1bit)         :       Existence of Code segment in RAM = always 1
       DPL(2bit)       :       Privilege level                  = 00 (we don't use access control)
       0(1bit)         :       fixed
       D(1bit)         ;       0 = 16bit code segment, 1 = 32bit code segment
       11(2bit)        ;       fixed
       0(1bit)         ;       fixed
       */

void put_idt(int num, void *_ihandler, unsigned char type){
	idt_desc *desc = (idt_desc*)IDT_ADDR;
	unsigned int ihandler = (unsigned int)_ihandler;

	desc[num].ihandler_low = (unsigned short)(ihandler & 0x0000FFFF);
	desc[num].cs = IDTS_INDEX; // segment descriptor index that include isr
	desc[num].no_use = 0;
	desc[num].type = type;
	desc[num].ihandler_high = (unsigned short) (ihandler >> 16);
}

void count10(void *args){
	(void)args;
	int i,j ;
	for(i = 0 ; i < 100; i++)
		for(j = 0 ; j < 10000 ; j++)
			;
}

/* this function is not implemented but I'll use this function for a while.
 *  *  * Because this is blocking function */
void file_read(){

	INTERRUPT_OFF();

	t_pcrn->prev = NULL;

	if(t_rdisk_wait[t_pcrn->t_sta_id] == NULL){
		t_rdisk_wait[t_pcrn->t_sta_id] = t_pcrn;		
		t_pcrn->next = NULL;
	}
	else{
		t_pcrn->next = t_rdisk_wait[t_pcrn->t_sta_id];		
		t_rdisk_wait[t_pcrn->t_sta_id]->prev = t_pcrn;
		t_rdisk_wait[t_pcrn->t_sta_id] = t_pcrn;
		
	}
	switch_task();
	INTERRUPT_ON();
}

/* Some pseudo code for context-switching*/

/*
 * void add_task_rdy(task *_tsk){
 *         t_rdy_bitmap |= bit_index[_tsk->t_sta_id];
 *         }
 *
 *         task* get_high_prio_task(void){
 *                 return t_rdy_list[map_table[t_rdy_bitmap]];
 *                 }
 * 
 */

/* Returning tasks release their task slot and leave their stack behind. */
static void task_entry(void)
{
	task *finished;

	INTERRUPT_ENABLE();
	t_pcrn->t_func(NULL);

	INTERRUPT_OFF();
	finished = t_pcrn;
	finished->next = t_empty_head;
	t_empty_head = finished;
	switch_task();
	prn_errcode("No task available after task exit\n");
}

ERR_CODE make_task(unsigned int priority, void (*entry)(void *), OSSTACK *bos)
{
	task *ptsk;
	OSSTACK *stack;

	if (priority >= MAX_TASK)
		return INVALID_PRIORITY;
	if (t_empty_head == NULL)
		return NO_MORE_TASK;

	ptsk = t_empty_head;
	t_empty_head = ptsk->next;
	ptsk->t_sta_id = priority;
	ptsk->t_func = entry;
	ptsk->t_timer_count = TIME_TO_RUN;

	/* Match x86_switch_stack's four pops and return address. */
	stack = bos + OS_STACK_SIZE / sizeof(*stack);
	*--stack = 0; /* Unused return address for task_entry. */
	*--stack = (OSSTACK)task_entry;
	*--stack = 0; /* EBP */
	*--stack = 0; /* EBX */
	*--stack = 0; /* ESI */
	*--stack = 0; /* EDI */
	ptsk->tos = stack;
	enqueue_ready(ptsk);
	return NO_ERR;
}

void OS_start(void)
{
	INTERRUPT_OFF();
	if (t_rdy_bitmap == 0)
		prn_errcode("NO task created\n");
	switch_task();
	INTERRUPT_ON();
}

void run_idle_task(void *args)
{
	(void)args;
	while (1) {
		INTERRUPT_OFF();
		if (t_rdy_bitmap != 0) {
			enqueue_ready(t_pcrn);
			switch_task();
		}
		else {
#ifdef kernel_debug
			exit(0);
#else
			/* STI delays interrupt delivery until after HLT begins. */
			__asm__ volatile ("sti; hlt" : : : "memory");
#endif
		}
		INTERRUPT_ON();
	}
}

void initOS(void){
	int i = 0 ;

	t_empty_head[i].prev = NULL;

	for(i = 0 ; i < MAX_TASK + MAX_FREE_TASK - 1 ; i++){
		t_empty_head[i].next = &t_empty_list[i+1];
		t_empty_list[i+1].prev = &t_empty_head[i];
	}	
	t_empty_head[i].next = NULL;
#ifdef kernel_debug
	make_task(MAX_TASK - 1, run_idle_task, debug_stacks[9]);
#else
	make_task(MAX_TASK - 1, run_idle_task, OS_Idle_Stack);
#endif
}

void initEvent(void){
	int i = 0 ;
	_free_event[i].prev = NULL;

	for(i = 0 ; i < MAX_EVENT-1 ; i++){
		_free_event[i].next = &_free_event[i+1];
		_free_event[i+1].prev = &_free_event[i];
	}
	_free_event[i].next = NULL;
	free_event = &(*_free_event);
}

event_s* make_sema(int _count){
	/* Get free event, if not return error */
	event_s* pevent = free_event;
	if(pevent == NULL){
		return NO_MORE_EVENT;
	}
	/* Seperate new event from free list */
	free_event = free_event->next;
	pevent->next = NULL;
	if(free_event != NULL)
		free_event->prev = NULL;

	/* enlist newerly creaed event to using list */
	pevent->next = using_event;
	if(using_event != NULL)
		using_event->prev = pevent;
	using_event = pevent;

	/* Make semaphore with count n*/
	pevent->e_type = EVENT_MUTEX;
	pevent->e_count = _count;
	pevent->e_ori_count = _count ; 

	/* In case of semaphore, event owner is only creator */
	pevent->e_owner = t_pcrn;

	return pevent;
}

ERR_CODE kill_sema(event_s* _sema){

	if(_sema->e_creator != t_pcrn)
		return NOT_OWNER;
	INTERRUPT_OFF();
	if(_sema->e_count == _sema->e_ori_count){
		/* I can kill it but before it has to wake all task up. */
		kill_event(_sema);
	}
	else{
		_sema->e_kill_request = PLEASE_KILL_IT;
		INTERRUPT_ON();
		return REQUEST_DEATH;
		/* Some task is using this mutex */
	}
	INTERRUPT_ON();
	return NO_ERR;
}	

ERR_CODE try_sema(event_s* _psema){	
	
	INTERRUPT_OFF();

	if(_psema->e_count == 0){
		/* A case current task must be slept */
		if(_psema->e_event_wait[t_pcrn->t_sta_id] == NULL){
			_psema->e_event_wait[t_pcrn->t_sta_id] = t_pcrn;
			_psema->e_wait_bitmap |= bit_index[t_pcrn->t_sta_id];
		}
		else{
			t_pcrn->next = _psema->e_event_wait[t_pcrn->t_sta_id];
			_psema->e_event_wait[t_pcrn->t_sta_id]->prev = t_pcrn;
			_psema->e_event_wait[t_pcrn->t_sta_id] = t_pcrn;
		}
		switch_task();
		if(_psema->e_count == 0){
			/* rtc woke me up, but it failed to get mutex */
			/* current task was already deleted from waiting list, So there is nothing I need to do.*/

			INTERRUPT_ON();
			return EVENT_TIMEOUT;
		}
	}
	/* Now It is time to get mutex */
	_psema->e_count -= 1;
	INTERRUPT_ON();
	return NO_ERR;
}

ERR_CODE rel_sema(event_s* _psema){	

	INTERRUPT_OFF();

	task* t_task;

	if(_psema->e_type != EVENT_SEMA) {
		INTERRUPT_ON();
		return TRY_TO_WRONG_REL;
	}

	_psema->e_count +=1;

	if(_psema->e_wait_bitmap == 0){
		INTERRUPT_ON();
		return NO_ERR;
	}

	/* Get the high priority task waiting this mutex */
	t_task = _psema->e_event_wait[map_table[_psema->e_wait_bitmap]];
	_psema->e_event_wait[t_task->t_sta_id] = t_task->next;
	if(_psema->e_event_wait[t_task->t_sta_id] != NULL)
		t_task->next->prev = NULL;
	else
		_psema->e_wait_bitmap &= ~bit_index[t_task->t_sta_id];
	
	t_task->next = NULL;
	if(t_rdy_list[t_task->t_sta_id] == NULL){
		t_task->next = NULL;
		t_rdy_list[t_task->t_sta_id] = t_task;
		t_rdy_list_end[t_task->t_sta_id] = t_task;
		t_rdy_bitmap |= bit_index[t_task->t_sta_id];
	}
	else{
		t_task->next = t_rdy_list[t_task->t_sta_id];
		t_rdy_list[t_task->t_sta_id]->prev = t_task;
		t_rdy_list[t_task->t_sta_id] = t_task;
	}

	reschedule_if_needed();
	INTERRUPT_ON();
	return NO_ERR;
}

event_s* make_mutex(void){	
	/* Get free event, if not return error */
	event_s* pevent = free_event;
	if(pevent == NULL){
		return NO_MORE_EVENT;
	}
	/* Seperate new event from free list */
	pevent->next = NULL;	

	free_event = free_event->next;
	if(free_event != NULL)
		free_event->prev = NULL;
	pevent->next = using_event;

	/* enlist newerly creaed event to using list */
	if(using_event != NULL)
		using_event->prev = pevent;
	using_event = pevent;

	/* Make semaphore with count n*/
	pevent->e_type = EVENT_MUTEX;
	pevent->e_count = 1;
	pevent->e_owner = NULL;


	return pevent;
}

void kill_event(event_s* _event){
	task* t_task;

	while(_event->e_wait_bitmap != 0){
		t_task = _event->e_event_wait[map_table[_event->e_wait_bitmap]];
		if(t_task->next != NULL)
			_event->e_event_wait[map_table[_event->e_wait_bitmap]] = t_task->next;
		else{
			_event->e_event_wait[t_task->t_sta_id] == NULL;
			_event->e_wait_bitmap &= ~bit_index[t_task->t_sta_id];
		}
		t_task->prev = NULL;
		if(t_rdy_list[t_task->t_sta_id] == NULL){
			t_task->next = NULL;
			t_rdy_list[t_task->t_sta_id] = t_task;
			t_rdy_list_end[t_task->t_sta_id] = t_task;
			t_rdy_bitmap |= bit_index[t_task->t_sta_id];
		}
		else{
			t_task->next = t_rdy_list[t_task->t_sta_id];
			t_rdy_list[t_task->t_sta_id]->prev = t_task;
			t_rdy_list[t_task->t_sta_id] = t_task;
		}
	}

	/* Now remove event from using and enlist it free list */
	if(_event->prev == NULL){
		if(_event->next != NULL){
			_event->next->prev =NULL;
			using_event = _event->next;
		}
	}
	else {
		_event->prev->next = _event->next;
		if(_event->next != NULL)
			_event->next->prev = _event->prev;
		else
			_event->prev->next = NULL;
	}

	_event->prev = NULL;
	_event->next = free_event;
	free_event = _event;

}

ERR_CODE kill_mutex(event_s* _mutex){

	if(_mutex->e_creator != t_pcrn)
		return NOT_OWNER;
	INTERRUPT_OFF();
	if(_mutex->e_count ==1){
		/* I can kill it but before it has to wake all task up. */
		kill_event(_mutex);
	}
	else{
		_mutex->e_kill_request = PLEASE_KILL_IT;
		INTERRUPT_ON();
		return REQUEST_DEATH;
		
		/* Some task is using this mutex */
	}
	INTERRUPT_ON();

	return NO_ERR;
}	

void call_event_killer(event_s* _event){
	_event->e_kill_request =PLEASE_KILL_IT;
}

ERR_CODE try_mutex(event_s* _mutex){
	INTERRUPT_OFF();

	if(_mutex->e_count == 0){
		/* A case current task must be slept */
		if(_mutex->e_event_wait[t_pcrn->t_sta_id] == NULL){
			_mutex->e_event_wait[t_pcrn->t_sta_id] = t_pcrn;
			_mutex->e_wait_bitmap |= bit_index[t_pcrn->t_sta_id];
		}
		else{
			t_pcrn->next = _mutex->e_event_wait[t_pcrn->t_sta_id];
			t_pcrn->next->prev = t_pcrn;
			_mutex->e_event_wait[t_pcrn->t_sta_id] = t_pcrn;
		}
		switch_task();
		if(_mutex->e_count == 0){
			/* rtc woke me up, but I failed to get mutex */
			/* Event already deleted from waiting list, So there is nothing I have to do.*/

			INTERRUPT_ON();
			return EVENT_TIMEOUT;
		}
	}
	/* Now It is time to get mutex */
	_mutex->e_count = 0 ;
	_mutex->e_owner = t_pcrn;
	INTERRUPT_ON();
	return NO_ERR;
}

ERR_CODE rel_mutex(event_s *_mutex){
	INTERRUPT_OFF();

	task* t_task;
	if( (_mutex->e_type != EVENT_MUTEX) ||(_mutex->e_count != 0)) {
		INTERRUPT_ON();
		return TRY_TO_WRONG_REL;
	}

	_mutex->e_count = 1;
	_mutex->e_owner = NULL;

	if(_mutex->e_wait_bitmap == 0){
		INTERRUPT_ON();
		return NO_ERR;
	}

	/* Get the high priority task waiting this mutex */
	t_task = _mutex->e_event_wait[map_table[_mutex->e_wait_bitmap]];
	_mutex->e_event_wait[t_task->t_sta_id] = t_task->next;
	if(_mutex->e_event_wait[t_task->t_sta_id] != NULL)
		t_task->next->prev = NULL;
	else
		_mutex->e_wait_bitmap &= ~bit_index[t_task->t_sta_id];

	t_task->prev = NULL;
	if(t_rdy_list[t_task->t_sta_id] == NULL){
		t_task->next = NULL;
		t_rdy_list[t_task->t_sta_id] = t_task;
		t_rdy_list_end[t_task->t_sta_id] = t_task;
		t_rdy_bitmap |= bit_index[t_task->t_sta_id];
	}
	else{
		t_task->next = t_rdy_list[t_task->t_sta_id];
		t_rdy_list[t_task->t_sta_id]->prev = t_task;
		t_rdy_list[t_task->t_sta_id] = t_task;
	}

	reschedule_if_needed();
	INTERRUPT_ON();
	return NO_ERR;
}

#ifndef	kernel_debug
int start_kernel(void){
#endif
#ifdef kernel_debug
int main(void){
#endif
	initOS();

#ifdef kernel_debug
	for (unsigned int i = 0; i < 9; ++i)
		make_task(i < 2 ? i + 1 : 3, count10, debug_stacks[i]);
#else
	make_task(1, count10, OS_STACK0);
	make_task(2, count10, OS_STACK1);
	make_task(3, count10, OS_STACK2);
	make_task(3, count10, OS_STACK3);
	make_task(3, count10, OS_STACK4);
	make_task(3, count10, OS_STACK5);
	make_task(3, count10, OS_STACK6);
	make_task(3, count10, OS_STACK7);
	make_task(3, count10, OS_STACK8);
#endif

	OS_start();
	dump_list(t_rdy_list);
	return 0;
}
