%include "init.inc"

[org 0x10000] ; location of ram address
[bits 32]

PM_Start:

        mov bx, SysDataSelector ; actually i don't know why it initialize segment twice.
        mov ds, bx
        mov es, bx
        mov fs, bx
        mov gs, bx
        mov ss, bx              ; set stack segment
        lea esp, [PM_Start] ; init stack pointer

;       Now it's time to copy kernel to proper location

        mov     esi,    0x10400 
        mov     edi,    0x200000
        mov     cx,     512 * Nr_kernel_sec

kernel_copy:

        rep     movsb           ; copy cx bytes from ds:esi to es:edi

        out 0x21, al            ; PIC1 interrupt unmaking only to timer, keyboard, PIC2
        dw      0x00eb, 0x00eb  ; Delay
        mov al, 0xFE            ;
        out 0xA1, al            ; PIC2 interrupt unmaking only to real time clock.
        dw      0x00eb, 0x00eb  ; Delay

        jmp 0x200000            ; Jump to kernel

printf:
        push eax
        push es
        mov ax, VideoSelector
        mov es, ax

printf_loop:
        mov al, byte [esi]
        mov byte [es:edi], al
        inc edi
        mov byte [es:edi], 0x06
        inc esi
        inc edi
        or al, al
        jz printf_end
        jmp printf_loop

printf_end:
        pop es
        pop eax
        ret 

;****************************************
;*************   IDT   ******************
;****************************************

;  15             7             0
; |     Handler offset 0~15      |
; |Handler code segment selector |
; |P|PL|0|D|1|1|0| Unused        |
; |     Hander offset 31~16      |


boot_stack:
        msgPMode db "We are in Protected Mode", 0
        times 1024-($-$$) db 0

