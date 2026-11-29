%include "init.inc"
%include "a20.inc"

org 0
bits 16
        jmp 07C0h:start
start:
        mov ax, cs                      ; code segment=07c0
        mov ds, ax                      ; data segment=07c0
        mov es, ax                      ; data segment=07c0

	mov bx, 0
reset:                                  ; HDD reset
        mov ax, 0			; Reset signal ax = 0 
					; #0 boot device is choosen by ROM-bios ;
        mov dl, 0               	; Drive=0 (BIOS default FDD)
        int 13h                 	; interrupt 0x13

	; if it failed 5 times, we can't handle this anymore.
	inc bx
	
	cmp bx, $6
	je hangover

        jc reset                	; again if error. 
	jmp passed
	
hangover:
	jmp $				; horrible code
		
passed:
        mov ax, 0xB800          	; ax=video frame buffer
        mov es, ax              	; es=video frame buffer
        mov di, 0               	; index register di = 0
        mov ax, word [msgBack]  	; ax = string
        mov cx, 0x7F            	; message string 127
		
					; Not it is time to fill background
paint:				
        mov word [es:di], ax
        add di,2
        dec cx
        jnz paint                       
read:

; You can find more information in here
; http://www.dcc.unicamp.br/~celio/mc404-2004/service_interrupts.html#int13h_00h 
; INT 13h / ah = 00h : disk reset
; INT 13h / ah = 02h : read disk sectors into memory
; INT 13h / ah = 03h ; write disk sectors

; when read sector
; al = number of sectors to read/ write (must be non-zero so 1st sector is 1, not zero)
; ch = cylinder number (0...79)
; cl = sector number (0...18)
; dh = head number (0...1)
; dl = drive number (0...3)
; es:bx : points to data_buffer

; return
; cf: set on error
; cf: clear if success
; ah: status 0(if success)
; al: number of sector transferred)


;	READ Setup.asm into proper position. It is the next position.

        mov ax, 0x1000          	; ES:BX = 1000:0000
                                	; setup.asm will be loaded into memory 0x10000 , 64kbytes
        mov     es,     ax              ;
        mov     bx,     0               ; so address is 0x10000
        mov     ah,     2               ; data to es:bx
        mov     al,     2               ; will two sector
        mov     ch,     0               ; 0st Cylinder
        mov     cl,     2               ; read from 2st sector
        mov     dh,     0               ; Head=0
        mov     dl,     0               ; Drive=0
        int     13h                     ; Read!

        jc read                 	; read again if error occurs

	; Okay We read Setup.asm properly. Now it is time to read setup.asm

	
        ; setup.asm ends at 00x10400(setup size=1kb , kernel will be loaded into it.

        mov     ax,     0x1040  	;ES:BX = 1040:0000
        mov     es,     ax		
        mov     bx,     0
        mov     ah,     2               ; data to es:bx

        ; will read number of kernel sector
        mov     al,     Nr_kernel_sec
        mov     ch,     0
        mov     cl,     4               ; read from 4th sector
        mov     dh,     0               ; Head = 0
        mov     dl,     0               ; Drive = 0
        int     13h                     ; read it!


	; Turn off the motor

        mov     dx,     0x3F2           ; Need to changed ?(0x3f2) is real mode interrupt hander to use turn off disk
                                	; But the problem is who is she? need to consider.
        xor     al,     al
        out     dx,     al              ; out 0 to 3f2 (turn off the motor)



	
        cli                             ; clear all interrupt
        call    a20_try_loop            ; turn a20 up


        mov     al,     0x11            ; PIC initialization
        out     0x20,   al              ; Master PIC
        dw      0x00eb, 0x00eb          ; jmp $+2, jmp $+2   ; delay
        out     0xA0,   al              ; Slave PIC
        dw      0x00eb, 0x00eb

	; ICW2 = |off7|off6|off5|off4|off3|0|0|0|
	; ICW2 = |0|0|1|0|0|0|0|0|
	; ICW2 = |0|0|1|0|1|0|0|0|      so interrupt starts from 0x28(#8 interrupt)
        mov     al,     0x20                    
	out     0x21,   al                      
	dw      0x00eb, 0x00eb          ; Delay
        mov     al,     0x28                    
	out     0xA1,   al              ; Delay
        dw      0x00eb, 0x00eb          

	; ICW3/Master= |S7|S6|S5|S4|S3|S2|S1|S0| ;
        ; ICW3/Slave = |0 | 0| 0| 0| 0|ID2|ID1|ID0|
        mov     al,     0x04            ; pin 3 is connected to PIC2
        out     0x21,   al              ;
        dw      0x00eb, 0x00eb          ; delay
        mov     al,     0x02            ; PIC1 pin number 2 is conntected to PIC2
        out     0xA1,   al
        dw      0x00eb, 0x00eb          ; delay
	
	; ICW4 = |0|0|0|No use|No use|No use|auto PIC reset/manual reset|8085/8086|
        mov     al,     0x01                    
	out     0x21,   al              ; use 8086 mode interrupt
        dw      0x00eb, 0x00eb          ; delay
        out     0xA1,   al
        dw      0x00eb, 0x00eb          ;delay
	
	; Mask all PIC2 interrupt, it will be enabled using C wrapper function
	; Mask all PIC1 interrupt, it will be enabled using C wrapper function
        mov     al,     0xFF
	out     0xA1,   al
        dw      0x00eb, 0x00eb          ; dealy
        mov     al,     0xFF            
        out     0x21,   al

        lgdt[gdtr]                      ; register global descriptor table

        mov     eax,    cr0             ; CR register
        or      eax,    0x00000001      ; to 32bit protected mode
        mov     cr0,    eax             ; yes

        jmp $+2                         ; for pipe line
        nop
        nop

        mov     bx,     SysDataSelector ; init segments for 32bit protected mode
        mov     ds,     bx
        mov     es,     bx
        mov     fs,     bx
        mov     gs,     bx
        mov     ss,     bx
        jmp     dword SysCodeSelector:0x10000 ; jmp to 2nd sector SysCodesSelector's base address = 0 ;

; below is just data
        msgBack db '.', 0x67

; gdtr  16+32 register
; limit         |0|0|0|0 | 0|0|0|0 | 0|0|0|0 | 0|0|0|0|
; base address  |0|0|0|0 | 0|0|0|0 | 0|0|0|0 | 0|0|0|0 | 0|0|0|0 | 0|0|0|0 | 0|0|0|0 | 0|0|0|0|
; gdt
; limit         |0|0|0|0 | 0|0|0|0 | 0|0|0|0 | 0|0|0|0|
; base          |0|0|0|0 | 0|0|0|0 | 0|0|0|0 | 0|0|0|0|
;               |P|DPL|S | T Y P E | Base addr 23 ~ 16|
;               | Base 31~24       | G|D|0|A |LIMIT19~16|

gdtr:   dw gdt_end - gdt - 1    ; GDT limit
        dd gdt+0x7C00           ; GDT base address  07c0h:gdt


; 0 ~ 0xb7fff system code and data area


gdt:
        dd 0, 0                                 ; NULL descriptor ;0x00 bytes(offset in gdt)

        ; Code segment descriptor - offset 0x08 bytes(offset in gdt)
        dw 0xF7FF ; offset        0x9F7FF  : block count : 9f800, and offset is 9F7FF
        dw 0x0000 ; base address  0x0
        db 0x00   ; base address field
        db 0x9A   ; 1001 1010 
		; segment in not mem/mem = mem ; DPL = 0,0 ; System seg/code or data = code or data
        db 0x49   ; 0100 1011 ; byte/block = byte ; 32/16 = 32 ; offset
        db 0x00   ; base address

        ; Data segment descriptor - offset 0x10 bytes(offset in gdt)
        dw 0xF7FF ; offset        0x9f7ff
        dw 0x0000 ; base address  0x0
        db 0x00   ; base address field
        db 0x92   ; 1001 1010 
		; segment in not mem/mem = mem ; DPL = 0,0 ; System seg/code or data = code or data
        db 0x49   ; 0100 1011 ; byte/block = byte ; 32/16 = 32 ; offset
        db 0x00   ; base address

        ; interrupt descriptor table segment descriptor - offset 0x10 bytes(offset in gdt)
        dw 0x7FF  ; offset        0x7ff
        dw 0xf800 ; base address  0xf800
        db 0x09   ; base address field
        db 0x92   ; 1001 1010 
		; segment in not mem/mem = mem ; DPL = 0,0 ; System seg/code or data = code or data
        db 0x40   ; 0100 1011 ; byte/block = byte ; 32/16 = 32 ; offset
        db 0x00   ; base address

        ; Video(color) memory segment descriptor -offset 0x20 bytes(offset in gdt)
        dw 0x7FFF ; offset 0x7fff
        dw 0x8000 ; base address 0xb8000
        db 0x0b   ; base address field
        db 0x92   ; 1001 0010 
		; segment in not mem/mem = mem ; DPL = 0,0 ; System seg/code or data = code or data
        db 0x40   ; 0100 0000 ; byte/block = byte ; 32/16 = 32
        db 0x00   ; base address

        ; Stack memory segement descriptor = memory range 1M ~ 2M-1bytes 
	; we reserve this memory block as user mode stack
        dw 0x00ff ; offset 0xfff
        dw 0x0000 ; base address 0x100000
        dw 0x10   ; base address field
        db 0x92   ; 1001 0010 
		; segment in not mem/mem = mem ; DPL = 0, 0 ; System seg/code or data = code or data
        db 0xC0   ; 1100 0000 ; bytes/block = block ; 32/16 = 32
        db 0x00   ; base address

        ; Kernel memory segment descriptor = memory range 2M~3M-1bytes 
	; we reserve this memory block as kernel image
        dw 0x00ff ; offset 0xfff
        dw 0x0000 ; base address 0x200000
        dw 0x20   ; base address field
        db 0x92   ; 1001 0010 
		; segment in not mem/mem = mem ; DPL = 0, 0; System seg/code or data = code or data
        db 0xC0   ; 1100 0000 ; bytes/block = block ; 32/16 = 32
        db 0x00   ; base address

                        ;;;;;;;;;;;;;;;;;;;;;;;;;;;;
                        ; Stack segment descriptor ;
                        ;;;;;;;;;;;;;;;;;;;;;;;;;;;;

        ;Stack segment descriptor for task1 - (offset in gdt)
        dw 0x00FF ; size of stack is 256bytes
        dw 0x0000 ; base address 0x100000
        dw 0x10   ; base address
        dw 0x92   ; 1001 0010
        db 0x40   ; 0100 0000 ; byte/block = byte ; 32/16 = 32
        db 0x00   ; base address

        ;Stack segment descriptor for task2 - (offset in gdt)
        dw 0x00FF ; size of stack is 256bytes
        dw 0x0100 ; base address 0x100100
        dw 0x10   ; base address
        dw 0x92   ; 1001 0010
        db 0x40   ; 0100 0000 ; byte/block = byte ; 32/16 = 32
        db 0x00   ; base address

        ;Stack segment descriptor for task3 - (offset in gdt)
        dw 0x00FF ; size of stack is 256bytes
        dw 0x0200 ; base address 0x100200
        dw 0x10   ; base address
        dw 0x92   ; 1001 0010
        db 0x40   ; 0100 0000 ; byte/block = byte ; 32/16 = 32
        db 0x00   ; base address

        ;Stack segment descriptor for task4 - (offset in gdt)
        dw 0x00FF ; size of stack is 256bytes
        dw 0x0300 ; base address 0x100300
        dw 0x10   ; base address
        dw 0x92   ; 1001 0010
        db 0x40   ; 0100 0000 ; byte/block = byte ; 32/16 = 32
        db 0x00   ; base address

        ;Stack segment descriptor for task5 - (offset in gdt)
        dw 0x00FF ; size of stack is 256bytes
        dw 0x0400 ; base address 0x100400
        dw 0x10   ; base address
        dw 0x92   ; 1001 0010
        db 0x40   ; 0100 0000 ; byte/block = byte ; 32/16 = 32
        db 0x00   ; base address

gdt_end:
            times 510-($-$$) db 0
            dw 0AA55h
