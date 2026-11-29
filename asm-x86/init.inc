; Basic Data value
IdtrAddr        equ 0x9f800
Nr_kernel_sec   equ 0x17        ;       23sector

; Segment descriptor offset

SysCodeSelector  equ 0x08
SysDataSelector  equ 0x10
VideoSelector   equ 0x18
IdtSegment      equ 0x20
StackSegment    equ 0x28
KernelSegment   equ 0x30

; We need to make task stack
Task1Stack  equ 0x38
Task2Stack  equ 0x40
Task3Stack  equ 0x48
Task4Stack  equ 0x50
Task5Stack  equ 0x58
Task6Stack  equ 0x60
Task7Stack  equ 0x68
Task8Stack  equ 0x70
Task9Stack  equ 0x78
Task10Stack equ 0x80
Task11Stack equ 0x88
Task12Stack equ 0x90
Task13Stack equ 0x98
Task14Stack equ 0xA0
Task15Stack equ 0xA8
Task16Stack equ 0xB0
Task17Stack equ 0xB8
Task18Stack equ 0xC0
Task19Stack equ 0xC8
Task20Stack equ 0xD0
Task21Stack equ 0xD8
Task22Stack equ 0xE0
Task23Stack equ 0xE8
Task24Stack equ 0xF0
Task25Stack equ 0xF8
Task26Stack equ 0x100
Task27Stack equ 0x108
Task28Stack equ 0x110
Task29Stack equ 0x118
Task30Stack equ 0x120
Task31Stack equ 0x128
Task32Stack equ 0x130
