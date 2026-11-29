gcc_args        = -m32 -g -mpreferred-stack-boundary=2 -Dx86 -DOS_TASKS="9"

asm_include     = -I./asm-x86/
nasm_bin_args   = -f bin $(asm_include)
nasm_coff_args  = -f coff $(asm_include)
asm_path        = ./asm-x86/


all:
	gcc $(gcc_args) -c mamos.c
	nasm $(nasm_coff_args) -o $(asm_path)interrupt.o $(asm_path)interrupt.asm
	gcc -m32 -c -o context_switch.o $(asm_path)context_switch.S
	nasm $(nasm_bin_args) -o $(asm_path)boot_sector.bin $(asm_path)boot_sector.asm
	nasm $(nasm_bin_args) -o $(asm_path)setup.bin $(asm_path)setup.asm

#	ld -o mamos -Ttext 0x200000 -e _start_mamos mamos.o $(asm_path)interrupt.o
#	nasm $(nasm_int_args) -o $(asm_path)core.o $(asm_path)core.asm

clean:
	rm -rf *.o mamos *.s *.i *.bin $(asm_path)*.bin $(asm_path)*.o

kernel:
	gcc $(gcc_args) -o mamos mamos.c $(asm_path)context_switch.S -Dkernel_debug

