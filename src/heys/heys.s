.extern S, U
.global sblock, ublock, permute

sblock:
    lea S(%rip), %rsi
    movzbq (%rsi, %rdi), %rax
    ret

ublock:
    lea U(%rip), %rsi
    movzbq (%rsi, %rdi), %rax
    ret

permute:
    mov $0b1000100010001000, %esi
    xor %rax, %rax

    # pext <mask> <src> <dst> because AT&T is fun(ny)
    pext %esi, %edi, %ecx
    or %ecx, %eax
    shl $4, %eax

    shr $1, %esi
    
    pext %esi, %edi, %ecx
    or %ecx, %eax
    shl $4, %eax
    
    shr $1, %esi

    pext %esi, %edi, %ecx
    or %ecx, %eax
    shl $4, %eax
    
    shr $1, %esi

    pext %esi, %edi, %ecx
    or %ecx, %eax

    ret
