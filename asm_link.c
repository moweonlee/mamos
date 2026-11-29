/*
 * The caller holds interrupts disabled while moving tasks between queues.
 * x86_switch_stack saves the callee-saved registers and resumes the selected
 * task at its original call site or its first-entry trampoline.
 */
extern void x86_switch_stack(OSSTACK **previous, OSSTACK *next);

static void enqueue_ready(task *entry)
{
	unsigned int priority = entry->t_sta_id;

	entry->next = NULL;
	entry->prev = t_rdy_list_end[priority];
	if (entry->prev != NULL)
		entry->prev->next = entry;
	else
		t_rdy_list[priority] = entry;
	t_rdy_list_end[priority] = entry;
	t_rdy_bitmap |= bit_index[priority];
}

void switch_task(void)
{
	static OSSTACK *boot_stack;
	task *previous = t_pcrn;
	task *next;
	unsigned int priority;

	if (t_rdy_bitmap == 0)
		return;

	priority = map_table[t_rdy_bitmap];
	next = t_rdy_list[priority];
	t_rdy_list[priority] = next->next;
	if (next->next != NULL)
		next->next->prev = NULL;
	else {
		t_rdy_list_end[priority] = NULL;
		t_rdy_bitmap &= ~bit_index[priority];
	}
	next->next = NULL;
	next->prev = NULL;
	t_pcrn = next;
	if (previous != next)
		x86_switch_stack(previous ? &previous->tos : &boot_stack, next->tos);
}

static void reschedule_if_needed(void)
{
	if (t_rdy_bitmap != 0 && map_table[t_rdy_bitmap] < t_pcrn->t_sta_id) {
		enqueue_ready(t_pcrn);
		switch_task();
	}
}
