#!/bin/sh
# Runs the real x86 stack exchange in a 32-bit Linux process.
set -eu
cd "$(dirname "$0")/.."
work=$(mktemp -d)
trap 'rm -r "$work"' EXIT
cat > "$work/stdio.h" <<'HEADER'
extern void *stderr;
int printf(const char *, ...);
int fprintf(void *, const char *, ...);
HEADER
cat > "$work/stdlib.h" <<'HEADER'
#define NULL ((void *)0)
_Noreturn void exit(int);
HEADER
cat > "$work/runtime.S" <<'ASSEMBLY'
	.text
	.globl _start, exit, printf, fprintf, stderr
_start:
	call test_start
	pushl $4
exit:
	movl 4(%esp), %ebx
	movl $1, %eax
	int $0x80
printf:
fprintf:
	xorl %eax, %eax
	ret
	.bss
stderr:
	.zero 4
	.section .note.GNU-stack,"",@progbits
ASSEMBLY
for optimization in -O0 -O2; do
	gcc -m32 "$optimization" -mpreferred-stack-boundary=2 \
		-ffreestanding -fno-pie -fno-stack-protector -nostdlib -static \
		-Dkernel_debug -Dx86 -DOS_TASKS=9 -I"$work" \
		"$work/runtime.S" asm-x86/context_switch.S tests/context_switch.c \
		-o "$work/context-switch"
	timeout 10 "$work/context-switch"
	printf 'Context switch passed (%s)\n' "$optimization"
done
