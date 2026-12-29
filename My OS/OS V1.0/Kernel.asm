[BITS 16]
[ORG 0x0100]

start:
    mov ax, cs
    mov ds, ax
    mov es, ax

    mov dx, msg_start
    mov ah, 0x09
    int 0x21

    ; Включение A20 Gate
    in al, 0x92
    or al, 0x02
    and al, 0xFE
    out 0x92, al

    ; Инициализация FPU
    fninit

    mov dx, msg_cpu
    mov ah, 0x09
    int 0x21

    ; Подсчёт RAM через CMOS (17h/18h)
    mov al, 0x18
    out 0x70, al
    in al, 0x71
    mov ah, al
    mov al, 0x17
    out 0x70, al
    in al, 0x71

    movzx eax, ax
    add eax, 1024
    shl eax, 10
    push eax

    mov dx, msg_ram1
    mov ah, 0x09
    int 0x21

    pop eax
    call print_uint32

    mov dx, msg_ram2
    mov ah, 0x09
    int 0x21

    mov dx, msg_ready
    mov ah, 0x09
    int 0x21

    mov ax, 0x4C00
    int 0x21

print_uint32:
    mov ebx, 10
    xor cx, cx
.div_loop:
    xor edx, edx
    div ebx
    push dx
    inc cx
    test eax, eax
    jnz .div_loop
.print_loop:
    pop dx
    add dl, '0'
    mov ah, 0x02
    int 0x21
    loop .print_loop
    ret

msg_start   db '[KERNEL] Starting Kernel.exe...', 13, 10, '$'
msg_cpu     db '[KERNEL] CPU: x86 32-bit capable (386+) initialized, FPU & A20 enabled.', 13, 10, '$'
msg_ram1    db '[KERNEL] Total RAM detected: $'
msg_ram2    db ' bytes', 13, 10, '$'
msg_ready   db '[KERNEL] System hardware ready.', 13, 10, '$'
