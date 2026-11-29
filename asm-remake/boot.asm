%include "init.inc"

[org 0]
        jmp 07C0h:start     

start:
        mov ax, cs		
        mov ds, ax		
        mov es, ax	
        mov ss, ax
        
	call reset
read:
        mov ax, 0x1000      ; ES:BX = 1000:0000
        mov es, ax          
        mov bx, 0           
        mov ah, 2           
        mov al, 2           ; will read 2 sector
        mov ch, 0           ; 0st Cylinder
        mov cl, 2           ; read from 2st sector 
        mov dh, 0           ; Head=0
        mov dl, 0	    ; Drive = 1
        int 13h             ; Read!
        jc read             ; read again if error occurs
        
	call reset
	
kernel:
	mov ax,0x1040
	mov es, ax
	mov bx, 0
	mov ah, 2           
        mov al, Nr_kernel_sec
        mov ch, 0           ; 0st Cylinder
        mov cl, 2           ; read from 4st sector 
        mov dh, 0           ; Head=0
        mov dl, 0	    ; Drive = 1
        int 13h             ; Read!
        jc kernel           ; read again if error occurs

	mov dx, 0x3F2	 
	xor al, al          
	out dx, al	
	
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
        
        ;need to make sufficient delay
                
	lgdt[gdtr]		; register global descriptor table
	
	mov ax, 0xB800	
	mov es, ax	    	
	mov di, 0		
	mov ax, word [msgBack] 
	mov cx, 0xFFFF	
paint:
	mov word [es:di], ax
	add di,2		
	dec cx		    
	jnz paint
	
        mov eax, cr0		; CR register
	or eax, 0x00000001		; to 32bit protected mode
	mov cr0, eax		; yes

 	jmp $+2			; for pipe line
 	nop	
	nop
	
	mov bx, SysDataSelector	; init segments for 32bit protected mode
	mov ds, bx
	mov es, bx
	mov fs, bx
	mov gs, bx
	mov ss, bx
        jmp dword SysCodeSelector:0x10000 ; jmp to 2nd sector
        
reset:                          

        mov ax, 0           
        mov dl, 0          
        int 13h             
        jc reset            
        ret

;msgBack db '.', 0x67
msgBack db '.', 0x00

gdtr:	dw gdt_end - gdt - 1	; GDT limit
	dd gdt+0x7C00           ; GDT base address
	
; 0 ~ 0xb7fff system code and data area
	
gdt:
	dd 0, 0 				; NULL descriptor ;0x00 bytes(offset in gdt)

	; Code segment descriptor - offset 0x08 bytes(offset in gdt)
	dw 0x7FFF ; offset        0xb7fff
	dw 0x0000 ; base address  0x0
	db 0x00   ; base address field
	db 0x9A   ; 1001 1010 ; segment in not mem/mem = mem ; DPL = 0,0 ; System seg/code or data = code or data
	db 0x4B   ; 0100 1011 ; byte/block = byte ; 32/16 = 32
	db 0x00	  ; base address
	
	; Data segment descriptor - offset 0x10 bytes(offset in gdt)
	dw 0x7FFF ; offset  	  0xb7fff 
	dw 0x0000 ; base address  0x0
	db 0x00	  ; base address field
	db 0x92	  ; 1001 1010 ; segment in not mem/mem = mem ; DPL = 0,0 ; System seg/code or data = code or data
	db 0x4B   ; 0100 1011 ; byte/block = byte ; 32/16 = 32
	db 0x00	  ; base address
	
	; Video(color) memory segment descriptor -offset 0x18 bytes(offset in gdt)
	dw 0xFFFF ; offset 0xffff
	dw 0x8000 ; base address 0xb8000
	db 0x0b   ; base address field
	db 0x92   ; 1001 0010 ; segment in not mem/mem = mem ; DPL = 0,0 ; System seg/code or data = code or data
	db 0x40	  ; 0100 0000 ; byte/block = byte ; 32/16 = 32
	db 0x00	  ; base address
	
			;;;;;;;;;;;;;;;;;;;;;;;;;;;;
			; Stack segment descriptor ;	
			;;;;;;;;;;;;;;;;;;;;;;;;;;;; 	
			
	;Stack segment descriptor for task1 - offset 0x20 bytes (offset in gdt)
	dw 0x00FF ; size of stack is 256bytes
	dw 0xFFEF ; base address 0x10ffef
	dw 0x10	  ; base address 
	dw 0x92	  ; 1001 0010  
	db 0x40	  ; 0100 0000 ; byte/block = byte ; 32/16 = 32
	db 0x00	  ; base address
	
	;Stack segment descriptor for task2 - offset 0x28bytes  (offset in gdt)
	dw 0x00FF ; size of stack is 256bytes
	dw 0x00EE ; base address 0x10ffef
	dw 0x11	  ; base address 
	dw 0x92	  ; 1001 0010  
	db 0x40	  ; 0100 0000 ; byte/block = byte ; 32/16 = 32
	db 0x00	  ; base address
	
	;Stack segment descriptor for task3 - offset 0x30bytes  (offset in gdt)
	dw 0x00FF ; size of stack is 256bytes
	dw 0x00EE ; base address 0x10ffef
	dw 0x11	  ; base address 
	dw 0x92	  ; 1001 0010  
	db 0x40	  ; 0100 0000 ; byte/block = byte ; 32/16 = 32
	db 0x00	  ; base address
	
	;Stack segment descriptor for task4 - offset 0x38bytes  (offset in gdt)
	dw 0x00FF ; size of stack is 256bytes
	dw 0x01ED ; base address 0x10ffef
	dw 0x11	  ; base address 
	dw 0x92	  ; 1001 0010  
	db 0x40	  ; 0100 0000 ; byte/block = byte ; 32/16 = 32
	db 0x00	  ; base address
	
	;Stack segment descriptor for task5 - offset 0x40bytes  (offset in gdt)
	dw 0x00FF ; size of stack is 256bytes
	dw 0x02EC ; base address 0x10ffef
	dw 0x11	  ; base address 
	dw 0x92	  ; 1001 0010  
	db 0x40	  ; 0100 0000 ; byte/block = byte ; 32/16 = 32
	db 0x00	  ; base address
	
gdt_end:
	    times 510-($-$$) db 0
            dw 0AA55h

