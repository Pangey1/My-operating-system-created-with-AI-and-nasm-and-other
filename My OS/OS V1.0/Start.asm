[BITS 16]
[ORG 0x100]

start:
    mov ah, 0x4A
    mov bx, 0x1000
    int 0x21

    ; 1. Читаем командную строку из PSP (0x0080 = длина, 0x0081.. = текст)
    xor cx, cx
    mov cl, [0x0080]
    test cl, cl
    jz .usage
    cmp cl, 126
    ja .usage

    mov si, 0x0081
    add si, cx
    mov byte [si], 0

    mov si, 0x0081
.skip_sp:
    cmp byte [si], ' '
    jne .got_arg
    inc si
    jmp .skip_sp

.got_arg:
    cmp byte [si], 0
    je .usage
    cmp byte [si], 13
    je .usage

    ; Копируем весь путь к программе (до пробела) в raw_path
    mov di, raw_path
.copy_raw:
    lodsb
    test al, al
    jz .no_tail
    cmp al, 13
    je .no_tail
    cmp al, ' '
    je .has_tail
    stosb
    jmp .copy_raw

.has_tail:
    mov byte [di], 0
    dec si
    mov di, cmd_tail + 1
    xor cx, cx
.copy_tail:
    lodsb
    test al, al
    jz .end_tail
    cmp al, 13
    je .end_tail
    stosb
    inc cx
    cmp cx, 125
    jb .copy_tail
.end_tail:
    mov byte [di], 13
    mov [cmd_tail], cl
    jmp .parse_path

.no_tail:
    mov byte [di], 0
    mov byte [cmd_tail], 0
    mov byte [cmd_tail + 1], 13

; 2. Разбираем путь вида C:\Win2\Setup.exe или Win2\Setup.exe или Setup.exe
.parse_path:
    mov si, raw_path

    ; Проверяем наличие буквы диска ("C:", "D:")
    cmp byte [si + 1], ':'
    jne .check_slash
    mov al, [si]
    and al, 0xDF
    sub al, 'A'
    mov dl, al
    mov ah, 0x0E            ; Переключаем диск
    int 0x21
    add si, 2

.check_slash:
    ; Ищем последний обратный слеш '\', чтобы отделить папку от имени файла
    mov bx, si              ; BX = начало имени файла
    mov dx, si              ; DX = начало пути папки
    xor cx, cx              ; CX = 1, если найден '\'
.scan_slash:
    lodsb
    test al, al
    jz .slash_done
    cmp al, '\'
    jne .scan_slash
    mov bx, si              ; Обновляем начало имени файла после '\'
    mov cx, 1
    jmp .scan_slash

.slash_done:
    test cx, cx
    jz .copy_filename       ; Папки в пути нет

    ; Если путь начинался с '\' (корень диска)
    cmp bx, dx
    jne .enter_dir
    push bx
    mov dx, root_dir
    mov ah, 0x3B
    int 0x21
    pop bx
    jmp .copy_filename

.enter_dir:
    ; Ставим 0 на месте последнего '\', чтобы получить имя папки
    mov byte [bx - 1], 0
    mov si, dx
    cmp byte [si], 0
    jne .do_cd
    mov dx, root_dir
.do_cd:
    push bx
    mov ah, 0x3B            ; Переходим в указанную папку
    int 0x21
    pop bx

.copy_filename:
    mov si, bx
    mov di, prog_name
    xor bl, bl              ; BL = 1, если в имени файла уже есть '.'
.cp_fn:
    lodsb
    test al, al
    jz .fn_done
    cmp al, '.'
    jne .st_fn
    mov bl, 1
.st_fn:
    stosb
    jmp .cp_fn
.fn_done:
    mov byte [di], 0

    test bl, bl
    jnz .launch_now

    ; Пробуем .EXE
    mov dword [di], '.EXE'
    mov byte [di + 4], 0
    call .exec_file
    jnc .exit_ok

    ; Пробуем .COM
    mov dword [di], '.COM'
    mov byte [di + 4], 0

.launch_now:
    call .exec_file
    jnc .exit_ok

    ; Выводим "Unknown command or file: <имя>"
    mov dx, msg_not_found
    mov ah, 0x09
    int 0x21

    mov si, raw_path
.print_bad_name:
    lodsb
    test al, al
    jz .bad_name_done
    mov dl, al
    mov ah, 0x02
    int 0x21
    jmp .print_bad_name
.bad_name_done:
    mov dx, msg_crlf
    mov ah, 0x09
    int 0x21

    mov ax, 0x0001
    int 0x33
    mov ax, 0x4C01
    int 0x21

.exit_ok:
    mov ax, 0x0001
    int 0x33
    mov ax, 0x4C00
    int 0x21

.usage:
    mov dx, msg_usage
    mov ah, 0x09
    int 0x21
    mov ax, 0x4C01
    int 0x21

.exec_file:
    mov ax, 0x0002
    int 0x33

    mov ax, cs
    mov [epb_cmd_seg], ax
    mov [epb_fcb1_seg], ax
    mov [epb_fcb2_seg], ax
    mov word [epb_cmd_off], cmd_tail

    mov dx, prog_name
    mov bx, epb
    mov ax, 0x4B00
    int 0x21
    ret

root_dir        db '\', 0
msg_usage       db 'Usage: start <program> [arguments]', 13, 10, '$'
msg_not_found   db 'Unknown command or file: $'
msg_crlf        db 13, 10, '$'

epb:
    dw 0
epb_cmd_off     dw 0
epb_cmd_seg     dw 0
    dw fcb_dummy
epb_fcb1_seg    dw 0
    dw fcb_dummy
epb_fcb2_seg    dw 0

fcb_dummy       times 16 db 0
raw_path        times 64 db 0
prog_name       times 32 db 0
cmd_tail        times 128 db 0
