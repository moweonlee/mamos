/*Context switching
 *	Rule1: Caller must disable interrupt before this function, and enable again just before exception
 *	Rule2: Caller don't need to care about ready list, only thing that caller have to do is insert current task in
 *	proper waiting list.
 *	Rule3: I think we don't need to store code segment register.
 *	Cause kernel code assembly code is mixed in one segment
 */

void _switch_task(void) {

/* Garbage code i want to remove this variable declaration. it's not simple */
/* But (mov     %esp,   t_phigh->tos) <- it doesn't work */

        OSSTACK* prev_sp;
        OSSTACK* next_sp = t_phigh->tos;

#ifndef kernel_debug
        /* Save current task's context */
        __asm__ ("pushal\n"
        	"pushfl\n"
	        "pushl  %es\n"
	        "pushl  %ds\n"
	        "mov    prev_sp, %esp\n");

        /* save current task's top of stack point */
       	t_pcrn->tos = prev_sp;
        /* Restore high priority task context */
        
        __asm__ ("mov   %esp,   next_sp\n"
                "popl   %ds\n"
                "popl   %es\n"
                "popfl\n"
                "popal\n");
        t_pcrn = t_phigh;
#endif
        INTERRUPT_ON();
}

void switch_task(void){
        /* before here, current task amust be recorded in the waiting list or ready list*/

        INTERRUPT_OFF();
	/* find a candidate task to switch and seperate it from ready list */
        t_phigh = t_rdy_list[map_table[t_rdy_bitmap]]; 
        if(t_phigh->next == NULL){
                t_rdy_list[t_phigh->t_sta_id] = NULL;
		t_rdy_list_end[t_phigh->t_sta_id] = NULL;
                t_rdy_bitmap &= ~bit_index[t_phigh->t_sta_id];
        }
        else{
                t_rdy_list[t_phigh->t_sta_id] = t_phigh->next;
                t_phigh->next->prev = NULL;
                t_phigh->next = NULL;
        }
        _switch_task();
}
/* Below two function was written to know current task's stack pointer
 * Butthese function must not be called. It is too expensive to be placed at switch function.
 */

/*
 * void set_sp(void* tos)
 * {
 *      __asm("movl     4(%esp), %eax");
 * 	__asm("movl     %eax,   %esp");
 * }
 *
 * void* get_cur_sp(void)
 * {
 * 	__asm("movl     %esp,   %eax");
 *      __asm("addl     $4,     %eax");
 * }
 */

