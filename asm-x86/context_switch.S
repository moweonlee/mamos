	.code32
	.text
	.globl x86_switch_stack
	.type x86_switch_stack, @function
x86_switch_stack:
	pushl %ebp
	pushl %ebx
	pushl %esi
	pushl %edi
	movl 20(%esp), %eax
	movl 24(%esp), %edx
	movl %esp, (%eax)
	movl %edx, %esp
	popl %edi
	popl %esi
	popl %ebx
	popl %ebp
	ret
	.size x86_switch_stack, .-x86_switch_stack
	.section .note.GNU-stack,"",@progbits
