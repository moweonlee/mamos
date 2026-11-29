%include "init.inc"

[org 0x10000]
[bits 32]

PM_Start:
	mov bx, SysDataSelector
	mov ds, bx
	mov es, bx
	mov fs, bx
	mov gs, bx
	mov ss, bx
	lea esp, [PM_Start]
	
	call a20_try_loop
	
	cli
	
 	mov     al,     0x11            ; pic initialization
        out     0x20,   al              ; master pic
        dw      0x00eb, 0x00eb          ; jmp $+2, jmp $+2   ; delay
        out     0xa0,   al              ; slave pic
        dw      0x00eb, 0x00eb

	; icw2 = |off7|off6|off5|off4|off3|0|0|0|
	; icw2 = |0|0|1|0|0|0|0|0|
	; icw2 = |0|0|1|0|1|0|0|0|      so interrupt starts from 0x28(#8 interrupt)
        mov     al,     0x20                    
	out     0x21,   al                      
	dw      0x00eb, 0x00eb          ; delay
        mov     al,     0x28                    
	out     0xa1,   al              ; delay
        dw      0x00eb, 0x00eb          

	; icw3/master= |s7|s6|s5|s4|s3|s2|s1|s0| ;
        ; icw3/slave = |0 | 0| 0| 0| 0|id2|id1|id0|
        mov     al,     0x04            ; pin 3 is connected to pic2
        out     0x21,   al              ;
        dw      0x00eb, 0x00eb          ; delay
        mov     al,     0x02            ; pic1 pin number 2 is conntected to pic2
        out     0xa1,   al
        dw      0x00eb, 0x00eb          ; delay
	
	; icw4 = |0|0|0|no use|no use|no use|auto pic reset/manual reset|8085/8086|
        mov     al,     0x01                    
	out     0x21,   al              ; use 8086 mode interrupt
        dw      0x00eb, 0x00eb          ; delay
        out     0xa1,   al
        dw      0x00eb, 0x00eb          ;delay
	
	; mask all pic2 interrupt, it will be enabled using c wrapper function
	; mask all pic1 interrupt, it will be enabled using c wrapper function
        mov     al,     0xff
	out     0xa1,   al
        dw      0x00eb, 0x00eb          ; dealy
        mov     al,     0xff            
        out     0x21,   al
	
	mov edi, 0
	lea esi, [msgPMode]
	call printf
		
	mov edi, 0xA0
	lea esi, [msg_a20_done]
	call printf
	
	cld
	mov ax, SysDataSelector
	mov es, ax
	xor eax, eax
	xor ecx, ecx
	mov ax,256		; IDT 영역에 256개의 빈 디스크립터를 복사한다.
	mov edi, 0

 loop_idt:
	lea esi, [idt_ignore]	
	mov cx,8		; 디스크립터 하나는 8바이트이다.
	rep movsb
	dec ax
	jnz loop_idt

	mov edi, 8*0x20		; 타이머 IDT 디스크립터를 복사한다.
	lea esi, [idt_timer]
	mov cx, 8
	rep movsb

	mov edi, 8*0x21         ; 키보드 IDT 디스크립터를 복사한다.
	lea esi, [idt_keyboard]
	mov cx, 8
	rep movsb

	lidt [idtr]
	
	mov al, 0xFC            ; 막아두었던 인터럽트 중, 
	out 0x21, al		; 타이머와 키보드만 다시 유효하게 한다.
	sti

	jmp $

a20_try_loop:
a20_none:
	push	dx
	call    a20_test
	jnz     a20_done

a20_bios:
	mov     ax, 0x2401 
	pushfd                                  ; 좀 지나치게 FLAG를 의심한다. 
	int     0x15
	popfd
	call    a20_test
	jnz     a20_done

a20_kbc:
	call    empty_8042
	call    a20_test                        ; BIOS 기능으로 구현이 되었다면 
	jnz     a20_done                        ; delay 된 반응
	mov     al, 0xD1                      ; command를 라이트한다.
	out     0x64, al
	call    empty_8042
	mov     al, 0xDF                      ; A20 on
	out    0x60, al
	call    empty_8042

a20_kbc_wait:
	xor     cx, cx
	a20_kbc_wait_loop:
	call    a20_test
	jnz     a20_done
	loop    a20_kbc_wait_loop

a20_fast:
	in      al, 0x92                      ; 제어포트 A
	or      al, 0x02                      ; "fast A20" 버젼은
	and     al, 0xFE                      ; 갑자기 RESET되지 않는다.
	out     0x92, al

a20_fast_wait:
	xor    cx, cx
a20_fast_wait_loop:
	call    a20_test
	jnz     a20_done
	loop    a20_fast_wait_loop

; A20이 아직도 반응을 보이지 않는다. 다시 해 본다. 
; 
	dec     byte [a20_tries]
	jnz     a20_try_loop

a20_die:
	hlt
	jmp     a20_die

a20_tries:
	db   A20_ENABLE_LOOPS


a20_done:
	ret
	ret

a20_test:

	push    cx
	push    ax
	
	xor     cx, cx
	mov     fs, cx                        ; Low memory
	dec     cx
	mov     gs, cx                        ; High memory area
	
	
	;;;;;;;;;;
	mov edi, 0xA0
	lea esi, [msg_a20_prob]
	call printf
	jmp $
	;;;;;;;;;;	
		
	
	mov     cx, A20_TEST_LOOPS
	mov     ax, word [fs:A20_TEST_ADDR]
	push    ax
	
a20_test_wait:
	inc     ax
	mov     word [fs:A20_TEST_ADDR], ax
	call    delay                           
	cmp     ax, word [gs:A20_TEST_ADDR+0x10]
	loop   a20_test_wait
	pop     word [fs:A20_TEST_ADDR]
	pop     ax
	pop     cx
	ret     

empty_8042:
	push   ecx
	mov    ecx, 100000

empty_8042_loop:
	dec    ecx
	jz     empty_8042_end_loop
	call   delay
	in     al, 0x64                      ; 8042 상태포트 
	test   al, 1                         ; 출력 버퍼 테스트
	jz     no_output
	call   delay
	in    al, 0x60                      ; 읽는다.
	jmp    empty_8042_loop
	
no_output:
	test   al, 2                         ; 입력 버퍼가 가득찼는가? 
	jnz    empty_8042_loop               ; yes - loop를 돈다.

empty_8042_end_loop:
	pop    ecx
	ret

delay:
	out    0x80, al
	ret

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
	
msg_a20_prob db "Probing A20 ----------------------", 0
msg_a20_done db "Turning A20 on................done", 0
msgPMode db 	"Jumping into..................done", 0	
msg_isr_ignore db "This is an ignorable interrupt", 0
msg_isr_32_timer db ".This is the timer interrupt", 0
msg_isr_33_keyboard db ".This is the keyboard interrupt", 0

idtr:	dw	256*8-1		; IDT 의 Limit 
	dd	0       	; IDT 의 Base Address

;****************************************
;****   Interrupt Service Rutines  ******
;****************************************
isr_ignore:
	push gs
	push fs
	push es
	push ds
	pushad
	pushfd

	mov al,0x20
	out 0x20,al

	mov ax, VideoSelector
	mov es, ax
	mov edi, (80*7*2)
	lea esi, [msg_isr_ignore]
	call printf
	
	popfd
	popad
	pop ds
	pop es
	pop fs
	pop gs
	
	iret

isr_32_timer:
	iret
	push gs
	push fs
	push es
	push ds
	pushad
	pushfd

	mov	al,0x20
	out	0x20,al

	mov ax, VideoSelector
	mov es, ax
	mov edi, (80*2*2)
	lea esi, [msg_isr_32_timer]
	call printf
	inc byte [msg_isr_32_timer]
	
	popfd
	popad
	pop ds
	pop es
	pop fs
	pop gs
	
	;iret

isr_33_keyboard:
	pushad
	push gs
	push fs
	push es
	push ds
	pushfd

	in	al,0x60

	mov	al,0x20
	out	0x20,al
		
	mov ax, VideoSelector
	mov es, ax
	mov edi, (80*4*2)
	lea esi, [msg_isr_33_keyboard]
	call printf
	inc byte [msg_isr_33_keyboard]
	
	popfd
	pop ds
	pop es
	pop fs
 	pop gs
 	popad
	iret

;****************************************
;*************   IDT   ******************
;****************************************
idt_ignore:	
	dw isr_ignore
	dw 0x08
	db 0
	db 0x8E
	dw 0x0001

idt_timer:
	dw isr_32_timer
	dw 0x08
	db 0
	db 0x8E
	dw 0x0001

idt_keyboard:
	dw isr_33_keyboard
	dw 0x08
	db 0
	db 0x8E
	dw 0x0001

times 1024-($-$$) db 0

