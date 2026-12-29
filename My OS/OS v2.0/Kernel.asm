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

; Задержка для "важности" инициализации
call delay_init

; Включение A20 Gate
mov dx, msg_a20
mov ah, 0x09
int 0x21
in al, 0x92
or al, 0x02
and al, 0xFE
out 0x92, al
call short_delay

; Инициализация FPU
mov dx, msg_fpu
mov ah, 0x09
int 0x21
fninit
call short_delay

; Проверка CPU
mov dx, msg_cpu
mov ah, 0x09
int 0x21
call check_cpu
call short_delay

; Подсчёт RAM через CMOS
mov dx, msg_ram_detect
mov ah, 0x09
int 0x21
call detect_ram
call short_delay

; Финальное сообщение
mov dx, msg_ready
mov ah, 0x09
int 0x21

; Выход
mov ax, 0x4C00
int 0x21

; ==========================================
; ЗАДЕРЖКИ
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
; ПРОВЕРКА CPU
; ==========================================
check_cpu:
push ax
push bx
; Проверяем наличие CPUID
pushfd
pop ax
mov bx, ax
xor ax, 0x200000
push ax
popfd
pushfd
pop ax
push bx
popfd
xor ax, bx
jz .no_cpuid
; Есть CPUID — получаем информацию
mov eax, 0x80000000
cpuid
cmp eax, 0x80000000
jbe .no_brand
mov eax, 0x80000002
cpuid
mov [cpu_brand], eax
mov eax, 0x80000003
cpuid
mov [cpu_brand + 4], eax
mov eax, 0x80000004
cpuid
mov [cpu_brand + 8], eax
mov [cpu_brand + 12], eax
mov byte [cpu_brand + 16], 0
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
pop bx
pop ax
ret

; ==========================================
; ОПРЕДЕЛЕНИЕ RAM
; ==========================================
detect_ram:
push eax
push ebx
push ecx
; Читаем CMOS: регистры 17h и 18h (расширенная память в КБ)
mov al, 0x18
out 0x70, al
in al, 0x71
mov ah, al
mov al, 0x17
out 0x70, al
in al, 0x71
movzx eax, ax
; eax теперь содержит КБ расширенной памяти
; Добавляем 1 МБ базовой памяти
add eax, 1024
; Сохраняем для вывода
mov [total_ram_kb], eax
; Выводим в КБ
mov dx, msg_ram_kb
mov ah, 0x09
int 0x21
call print_uint32
mov dx, msg_ram_kb_suffix
mov ah, 0x09
int 0x21
; Также выводим в МБ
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
pop ecx
pop ebx
pop eax
ret

; ==========================================
; ВЫВОД ЧИСЕЛ И СТРОК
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
; ДАННЫЕ
; ==========================================
msg_start       db '[KERNEL v2.0] Initializing system...', 13, 10, '$'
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