%include "init.inc"
segment .text

global _isr_ignore
global _isr_zero_divide 
global _isr_32_timer
global _isr_33_keyboard
global _isr_40_rtc
global _enable_interrupt
global _enable_PIC

_enable_PIC
        push ebp
        mov  ebp,       esp
        push eax
        mov al, 0xF8            ;
        out 0x21, al            ; PIC1 interrupt unmaking only to timer, keyboard, PIC2
        dw      0x00eb, 0x00eb          ; Delay

        mov al, 0xFE            ;
        out 0xA1, al            ; PIC2 interrupt unmaking only to real time clock.
        dw      0x00eb, 0x00eb          ; Delay
        pop eax
        pop ebp
        ret

_enable_interrupt
        push esp
        mov  ebp,       esp
        lidt [idtr]
        sti                     ; set interrupt
        pop ebp
        ret

;****************************************
;****   Interrupt Service Rutines  ******
;****************************************

; don't need anymore
;_isr_ignore:
;       push gs
;       push fs
;       push es
;       push ds
;       pushad
;       pushfd
;
;       popfd
;       popad
;       pop ds
;       pop es
;       pop fs
;       pop gs
;
;       iret
;
;
;_isr_zero_devide:
;       push gs
;       push fs
;       push es
;       push ds
;       pushad
;       pushfd
;
;       jmp $
;
;       popfd
;       popad
;       pop ds
;       pop es
;       pop fs
;       pop gs
;
;       iret
;
;_isr_32_timer:
;       push gs
;       push fs
;       push es
;       push ds
;       pushad
;       pushfd
;
;
;;      call _timer_isr ;C function
;
;       popfd
;       popad
;       pop ds
;       pop es
;       pop fs
;       pop gs
;
;       iret
;
;_isr_33_keyboard:
;       pushad
;       push gs
;       push fs
;       push es
;       push ds
;       pushfd
;
;
;       popfd
;       pop ds
;       pop es
;       pop fs
;       pop gs
;       popad
;       iret
;
;_isr_40_rtc:
;
;       pushad
;       push gs
;       push fs
;       push es
;       push ds
;       pushfd
;
;;      call _rtc_isr ;C function
;
;       popfd
;       pop ds
;       pop es
;       pop fs
;       pop gs
;       popad
;
;       iret


segment .data
idtr:   dw      256*8-1         ; IDT  Limit
        dd      IdtrAddr        ; IDT  Base Address

