[BITS 16]
[ORG 0x0100]

start:
    mov ax, cs
    mov ds, ax
    mov es, ax

    ; Приветствие
    mov dx, msg_start
    mov ah, 0x09
    int 0x21
    call delay_init

    ; Включение A20 Gate (ИСПРАВЛЕНО)
    mov dx, msg_a20
    mov ah, 0x09
    int 0x21
    in al, 0x92
    or al, 0x02
    out 0x92, al
    call short_delay

    ; Инициализация FPU
    mov dx, msg_fpu
    mov ah, 0x09
    int 0x21
    fninit
    call short_delay

    ; Проверка CPU (ИСПРАВЛЕНО: 32-битные регистры)
    mov dx, msg_cpu
    mov ah, 0x09
    int 0x21
    call check_cpu
    call short_delay

    ; Подсчёт RAM
    mov dx, msg_ram_detect
    mov ah, 0x09
    int 0x21
    call detect_ram
    call short_delay

    ; Финальное сообщение
    mov dx, msg_ready
    mov ah, 0x09
    int 0x21

    mov ax, 0x4C00
    int 0x21

; ==========================================
; Задержки
; ==========================================

delay_init:
    push cx
    push dx
    mov dx, 5
.delay_loop:
    mov cx, 0xFFFF
.inner_loop:
    nop
    nop
    nop
    loop .inner_loop
    dec dx
    jnz .delay_loop
    pop dx
    pop cx
    ret

short_delay:
    push cx
    mov cx, 0x8000
.loop:
    nop
    loop .loop
    pop cx
    ret

; ==========================================
; Проверка CPU (ИСПРАВЛЕНО)
; ==========================================

check_cpu:
    push eax
    push ebx
    pushfd
    pop eax              ; 32-битный EAX
    mov ebx, eax
    xor eax, 0x200000    ; 32-битный XOR
    push eax
    popfd
    pushfd
    pop eax
    push ebx
    popfd
    xor eax, ebx
    jz .no_cpuid

    mov eax, 0x80000000
    cpuid
    cmp eax, 0x80000000
    jbe .no_brand
    mov eax, 0x80000002
    cpuid
    mov [cpu_brand], eax
    mov [cpu_brand + 4], ebx
    mov eax, 0x80000003
    cpuid
    mov [cpu_brand + 8], eax
    mov [cpu_brand + 12], ebx
    mov eax, 0x80000004
    cpuid
    mov [cpu_brand + 16], eax
    mov [cpu_brand + 20], ebx
    mov [cpu_brand + 24], ecx
    mov [cpu_brand + 28], edx
    mov byte [cpu_brand + 47], 0
    mov dx, msg_cpu_brand
    mov ah, 0x09
    int 0x21
    mov si, cpu_brand
    call print_string
    mov dx, msg_crlf
    mov ah, 0x09
    int 0x21
    jmp .check_done
.no_brand:
    mov dx, msg_cpu_generic
    mov ah, 0x09
    int 0x21
    jmp .check_done
.no_cpuid:
    mov dx, msg_cpu_old
    mov ah, 0x09
    int 0x21
.check_done:
    pop ebx
    pop eax
    ret

; ==========================================
; Определение RAM (УЛУЧШЕНО: E820 + CMOS fallback)
; ==========================================

detect_ram:
    push eax
    push ebx
    push ecx
    push edx

    ; Пробуем INT 15h / E820h
    mov edx, 0x534D4150   ; 'SMAP'
    xor ebx, ebx
    xor bp, bp
    mov di, e820_buf
    mov dword [total_ram_kb], 0

.e820_loop:
    mov eax, 0x0000E820
    mov ecx, 20
    int 0x15
    jc .e820_failed
    cmp eax, 0x534D4150
    jne .e820_failed

    ; Проверяем, что это usable RAM (тип 1)
    cmp dword [di + 16], 1
    jne .e820_next

    ; base + length
    mov eax, [di]
    mov ecx, [di + 8]
    add eax, ecx
    shr eax, 10           ; в КБ
    cmp eax, [total_ram_kb]
    jbe .e820_next
    mov [total_ram_kb], eax

.e820_next:
    inc bp
    test ebx, ebx
    jnz .e820_loop
    jmp .ram_detected

.e820_failed:
    ; Fallback: CMOS (ограничен 64 МБ)
    test bp, bp
    jnz .ram_detected
    mov al, 0x18
    out 0x70, al
    in al, 0x71
    mov ah, al
    mov al, 0x17
    out 0x70, al
    in al, 0x71
    movzx eax, ax
    add eax, 1024
    mov [total_ram_kb], eax

.ram_detected:
    mov eax, [total_ram_kb]
    mov dx, msg_ram_kb
    mov ah, 0x09
    int 0x21
    call print_uint32
    mov dx, msg_ram_kb_suffix
    mov ah, 0x09
    int 0x21

    mov eax, [total_ram_kb]
    mov ebx, 1024
    xor edx, edx
    div ebx
    mov [total_ram_mb], eax
    mov dx, msg_ram_mb
    mov ah, 0x09
    int 0x21
    mov eax, [total_ram_mb]
    call print_uint32
    mov dx, msg_ram_mb_suffix
    mov ah, 0x09
    int 0x21

    pop edx
    pop ecx
    pop ebx
    pop eax
    ret

; ==========================================
; Вывод чисел и строк
; ==========================================

print_uint32:
    push eax
    push ebx
    push ecx
    push edx
    mov ebx, 10
    xor ecx, ecx
.div_loop:
    xor edx, edx
    div ebx
    push dx
    inc ecx
    test eax, eax
    jnz .div_loop
.print_loop:
    pop dx
    add dl, '0'
    mov ah, 0x02
    int 0x21
    loop .print_loop
    pop edx
    pop ecx
    pop ebx
    pop eax
    ret

print_string:
    push ax
    push dx
.ps_loop:
    lodsb
    test al, al
    jz .ps_done
    mov dl, al
    mov ah, 0x02
    int 0x21
    jmp .ps_loop
.ps_done:
    pop dx
    pop ax
    ret

; ==========================================
; Данные
; ==========================================

msg_start       db '[KERNEL v4.0] Initializing system...', 13, 10, '$'
msg_a20         db '[KERNEL] Enabling A20 gate...', 13, 10, '$'
msg_fpu         db '[KERNEL] Initializing FPU...', 13, 10, '$'
msg_cpu         db '[KERNEL] Detecting CPU...', 13, 10, '$'
msg_cpu_brand   db '[KERNEL] CPU: $'
msg_cpu_generic db '[KERNEL] CPU: x86 32-bit (386+ compatible)', 13, 10, '$'
msg_cpu_old     db '[KERNEL] CPU: x86 16-bit (pre-386)', 13, 10, '$'
msg_ram_detect  db '[KERNEL] Detecting RAM...', 13, 10, '$'
msg_ram_kb      db '[KERNEL] Total RAM: $'
msg_ram_kb_suffix db ' KB', 13, 10, '$'
msg_ram_mb      db '[KERNEL] Total RAM: $'
msg_ram_mb_suffix db ' MB', 13, 10, '$'
msg_ready       db '[KERNEL] System hardware ready. Launching shell...', 13, 10, '$'
msg_crlf        db 13, 10, '$'

cpu_brand       times 48 db 0
total_ram_kb    dd 0
total_ram_mb    dd 0
e820_buf        times 20 db 0