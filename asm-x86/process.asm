%include "init.inc"
segment .text

global _context_switch


extern t_phigh
extern t_pcrn

_context_switch
        pushal
        pushfl
        push    es
        push    ds

        ;stack pointer must be stored at proper place



        pop     ds
        pop     es
        popfl
        popal
        ret


