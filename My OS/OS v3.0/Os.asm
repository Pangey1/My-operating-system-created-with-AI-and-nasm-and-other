[BITS 16]
[ORG 0x100]

start:
    push cs
    pop ds
    push cs
    pop es

    call init_kernel
    push cs
    pop ds
    push cs
    pop es

    call init_mouse

    mov dx, msg_welcome
    mov ah, 0x09
    int 0x21

main_loop:
    call print_prompt
    mov dx, cmd_input
    mov ah, 0x0A
    int 0x21
    mov dx, msg_crlf
    mov ah, 0x09
    int 0x21

    xor cx, cx
    mov cl, [cmd_input + 1]
    test cl, cl
    jz main_loop
    mov si, cmd_input + 2
    mov di, si
    add di, cx
    mov byte [di], 0

.skip_leading:
    cmp byte [si], ' '
    jne .check_empty
    inc si
    jmp .skip_leading
.check_empty:
    cmp byte [si], 0
    je main_loop

    ; Смена диска
    cmp byte [si + 1], ':'
    jne .not_drive_switch
    cmp byte [si + 2], 0
    je .do_drive_switch
    cmp byte [si + 2], ' '
    jne .not_drive_switch
.do_drive_switch:
    mov al, [si]
    and al, 0xDF
    sub al, 'A'
    cmp al, 25
    ja .bad_drive
    mov dl, al
    mov ah, 0x0E
    int 0x21
    mov ah, 0x19
    int 0x21
    cmp al, dl
    jne .bad_drive
    jmp main_loop
.bad_drive:
    mov dx, msg_bad_drv
    mov ah, 0x09
    int 0x21
    jmp main_loop

.not_drive_switch:
    mov bx, si
    mov di, cmd_help
    call strcmp_cmd
    je do_help
    mov si, bx
    mov di, cmd_cls
    call strcmp_cmd
    je do_cls
    mov si, bx
    mov di, cmd_ver
    call strcmp_cmd
    je do_ver
    mov si, bx
    mov di, cmd_dir
    call strcmp_cmd
    je do_dir
    mov si, bx
    mov di, cmd_cd
    call strcmp_cd
    je do_cd
    mov si, bx
    mov di, cmd_create
    call strcmp_cmd
    je do_create
    mov si, bx
    mov di, cmd_remove
    call strcmp_cmd
    je do_remove
    mov si, bx
    mov di, cmd_copy
    call strcmp_cmd
    je do_copy
    mov si, bx
    mov di, cmd_ren
    call strcmp_cmd
    je do_ren
    mov si, bx
    mov di, cmd_setver
    call strcmp_cmd
    je do_setver
    mov si, bx
    mov di, cmd_shutdown
    call strcmp_cmd
    je do_shutdown
    mov si, bx
    mov di, cmd_exit
    call strcmp_cmd
    je do_exit
    ; === НОВОЕ: распознавание команды start ===
    mov si, bx
    mov di, cmd_start
    call strcmp_cmd
    je do_start
    ; === конец блока ===

    mov si, bx
    jmp do_launch_via_start

; === НОВОЕ: обработчик команды start ===
do_start:
    cmp byte [si], 0
    je do_launch_via_start
    inc si
.ds_sp:
    cmp byte [si], ' '
    jne do_launch_via_start
    inc si
    jmp .ds_sp
; === конец блока ===

; ==========================================
; Инициализация KERNEL.EXE
; ==========================================

init_kernel:
    mov ax, cs
    mov [epb_cmd_seg], ax
    mov [epb_fcb1_seg], ax
    mov [epb_fcb2_seg], ax
    mov dx, kernel_file
    mov bx, exec_param_block
    mov ax, 0x4B00
    int 0x21
    jc .kernel_missing
    mov ah, 0x4D
    int 0x21
    test al, al
    jnz .kernel_failed
    ret
.kernel_missing:
    mov dx, msg_kern_miss
    mov ah, 0x09
    int 0x21
    jmp .halt_system
.kernel_failed:
    mov dx, msg_kern_err
    mov ah, 0x09
    int 0x21
.halt_system:
    cli
    hlt
    jmp .halt_system

; ==========================================
; Мышь
; ==========================================

init_mouse:
    xor ax, ax
    int 0x33
    test ax, ax
    jz .no_mouse
    mov ax, 0x0001
    int 0x33
    mov dx, msg_mouse_ok
    mov ah, 0x09
    int 0x21
    ret
.no_mouse:
    mov dx, msg_mouse_no
    mov ah, 0x09
    int 0x21
    ret

; ==========================================
; Команды shell
; ==========================================

do_help:
    mov dx, msg_help
    mov ah, 0x09
    int 0x21
    jmp main_loop

do_cls:
    mov ax, 0x0003
    int 0x10
    mov ax, 0x0001
    int 0x33
    jmp main_loop

do_ver:
    mov dx, msg_ver
    mov ah, 0x09
    int 0x21
    mov ah, 0x30
    int 0x21
    push ax
    xor ah, ah
    call print_num16
    mov dl, '.'
    mov ah, 0x02
    int 0x21
    pop ax
    mov al, ah
    xor ah, ah
    call print_num16
    mov dx, msg_crlf
    mov ah, 0x09
    int 0x21
    jmp main_loop

do_dir:
    mov dx, msg_dir_hdr
    mov ah, 0x09
    int 0x21
    mov dx, dta_buf
    mov ah, 0x1A
    int 0x21
    mov dx, wildcard_all
    mov cx, 0x16
    mov ah, 0x4E
    int 0x21
    jc .dir_empty
.dir_loop:
    mov si, dta_buf + 0x1E
    mov cx, 32
.print_name:
    lodsb
    test al, al
    jz .pad_name
    mov dl, al
    mov ah, 0x02
    int 0x21
    dec cx
    jnz .print_name
    jmp .check_attr
.pad_name:
    test cx, cx
    jz .check_attr
.pad_loop:
    mov dl, ' '
    mov ah, 0x02
    int 0x21
    loop .pad_loop
.check_attr:
    test byte [dta_buf + 0x15], 0x10
    jnz .is_dir
    mov ax, [dta_buf + 0x1A]
    mov dx, [dta_buf + 0x1C]
    call print_num32
    mov dx, msg_bytes_lbl
    mov ah, 0x09
    int 0x21
    jmp .next_entry
.is_dir:
    mov dx, msg_dir_tag
    mov ah, 0x09
    int 0x21
.next_entry:
    mov ah, 0x4F
    int 0x21
    jnc .dir_loop
    jmp main_loop
.dir_empty:
    mov dx, msg_no_files
    mov ah, 0x09
    int 0x21
    jmp main_loop

do_cd:
    add si, 2
.cd_skip:
    cmp byte [si], ' '
    jne .cd_arg
    inc si
    jmp .cd_skip
.cd_arg:
    cmp byte [si], 0
    je .cd_show
    mov dx, si
    mov ah, 0x3B
    int 0x21
    jc .cd_fail
    jmp main_loop
.cd_show:
    call print_prompt
    mov dx, msg_crlf
    mov ah, 0x09
    int 0x21
    jmp main_loop
.cd_fail:
    mov dx, msg_cd_err
    mov ah, 0x09
    int 0x21
    jmp main_loop

do_create:
    add si, 6
.cr_sp:
    cmp byte [si], ' '
    jne .cr_chk
    inc si
    jmp .cr_sp
.cr_chk:
    cmp byte [si], 0
    je .cr_usage
    mov di, arg1_buf
    mov cx, 4
    mov al, [si]
    and al, 0xDF
    cmp al, 'F'
    jne .cr_chk_dir
    mov ax, [si + 1]
    and ax, 0xDFDF
    cmp ax, 'LI'
    jne .cr_chk_dir
    mov al, [si + 3]
    and al, 0xDF
    cmp al, 'E'
    jne .cr_chk_dir
    cmp byte [si + 4], ' '
    je .cr_is_file
.cr_chk_dir:
    mov al, [si]
    and al, 0xDF
    cmp al, 'D'
    jne .cr_usage
    mov ax, [si + 1]
    and ax, 0xDFDF
    cmp ax, 'RI'
    jne .cr_usage
    mov al, [si + 3]
    and al, 0xDF
    cmp al, ' '
    jne .cr_usage
    add si, 4
.crd_sp:
    cmp byte [si], ' '
    jne .crd_nm
    inc si
    jmp .crd_sp
.crd_nm:
    cmp byte [si], 0
    je .cr_usage
    mov dx, si
    mov ah, 0x39
    int 0x21
    jc .cr_fail
    mov dx, msg_dir_ok
    mov ah, 0x09
    int 0x21
    jmp main_loop
.cr_is_file:
    add si, 5
.crf_sp:
    cmp byte [si], ' '
    jne .crf_nm
    inc si
    jmp .crf_sp
.crf_nm:
    cmp byte [si], 0
    je .cr_usage
    mov di, arg1_buf
.crf_cp:
    lodsb
    test al, al
    jz .crf_no_txt
    cmp al, ' '
    je .crf_has_txt
    stosb
    jmp .crf_cp
.crf_no_txt:
    mov byte [di], 0
    mov word [text_len], 0
    jmp .crf_do
.crf_has_txt:
    mov byte [di], 0
.crf_tsp:
    cmp byte [si], ' '
    jne .crf_tstart
    inc si
    jmp .crf_tsp
.crf_tstart:
    mov di, text_buf
    xor cx, cx
.crf_tcp:
    lodsb
    test al, al
    jz .crf_tdone
    stosb
    inc cx
    cmp cx, 250
    jb .crf_tcp
.crf_tdone:
    mov word [di], 0x0A0D
    add cx, 2
    mov [text_len], cx
.crf_do:
    mov dx, arg1_buf
    xor cx, cx
    mov ah, 0x3C
    int 0x21
    jc .cr_fail
    mov bx, ax
    mov cx, [text_len]
    test cx, cx
    jz .crf_close
    mov dx, text_buf
    mov ah, 0x40
    int 0x21
.crf_close:
    mov ah, 0x3E
    int 0x21
    mov dx, msg_file_ok
    mov ah, 0x09
    int 0x21
    jmp main_loop
.cr_usage:
    mov dx, msg_cr_use
    mov ah, 0x09
    int 0x21
    jmp main_loop
.cr_fail:
    mov dx, msg_cr_err
    mov ah, 0x09
    int 0x21
    jmp main_loop

do_remove:
    add si, 6
.rm_sp:
    cmp byte [si], ' '
    jne .rm_chk
    inc si
    jmp .rm_sp
.rm_chk:
    cmp byte [si], 0
    je .rm_usage
    mov dx, si
    mov ah, 0x41
    int 0x21
    jnc .rm_ok
    mov dx, si
    mov ah, 0x3A
    int 0x21
    jc .rm_fail
.rm_ok:
    mov dx, msg_rm_ok
    mov ah, 0x09
    int 0x21
    jmp main_loop
.rm_usage:
    mov dx, msg_rm_use
    mov ah, 0x09
    int 0x21
    jmp main_loop
.rm_fail:
    mov dx, msg_rm_err
    mov ah, 0x09
    int 0x21
    jmp main_loop

do_copy:
    add si, 4
.cp_sp1:
    cmp byte [si], ' '
    jne .cp_a1
    inc si
    jmp .cp_sp1
.cp_a1:
    cmp byte [si], 0
    je .cp_usage
    mov di, arg1_buf
.cp_l1:
    lodsb
    test al, al
    jz .cp_usage
    cmp al, ' '
    je .cp_d1
    stosb
    jmp .cp_l1
.cp_d1:
    mov byte [di], 0
.cp_sp2:
    cmp byte [si], ' '
    jne .cp_a2
    inc si
    jmp .cp_sp2
.cp_a2:
    cmp byte [si], 0
    je .cp_usage
    mov di, arg2_buf
.cp_l2:
    lodsb
    test al, al
    jz .cp_d2
    cmp al, ' '
    je .cp_d2
    stosb
    jmp .cp_l2
.cp_d2:
    mov byte [di], 0

    ; Открываем source
    mov dx, arg1_buf
    xor al, al
    mov ah, 0x3D
    int 0x21
    jc .cp_fail
    mov [src_handle], ax

    ; Создаём destination
    mov dx, arg2_buf
    xor cx, cx
    mov ah, 0x3C
    int 0x21
    jc .cp_fail_close_src
    mov [dst_handle], ax

    ; Цикл копирования
.cp_loop:
    mov bx, [src_handle]
    mov dx, copy_buf
    mov cx, 4096
    mov ah, 0x3F
    int 0x21
    jc .cp_fail_close_both
    test ax, ax
    jz .cp_done_loop
    mov [bytes_read], ax

    mov bx, [dst_handle]
    mov dx, copy_buf
    mov cx, [bytes_read]
    mov ah, 0x40
    int 0x21
    jc .cp_fail_close_both
    jmp .cp_loop

.cp_done_loop:
    mov bx, [src_handle]
    mov ah, 0x3E
    int 0x21
    mov bx, [dst_handle]
    mov ah, 0x3E
    int 0x21
    mov dx, msg_cp_ok
    mov ah, 0x09
    int 0x21
    jmp main_loop

.cp_fail_close_both:
    mov bx, [src_handle]
    mov ah, 0x3E
    int 0x21
    mov bx, [dst_handle]
    mov ah, 0x3E
    int 0x21
    jmp .cp_fail
.cp_fail_close_src:
    mov bx, [src_handle]
    mov ah, 0x3E
    int 0x21
.cp_usage:
    mov dx, msg_cp_use
    mov ah, 0x09
    int 0x21
    jmp main_loop
.cp_fail:
    mov dx, msg_cp_err
    mov ah, 0x09
    int 0x21
    jmp main_loop

do_ren:
    add si, 3
.rn_sp1:
    cmp byte [si], ' '
    jne .rn_a1
    inc si
    jmp .rn_sp1
.rn_a1:
    cmp byte [si], 0
    je .rn_usage
    mov di, arg1_buf
.rn_l1:
    lodsb
    test al, al
    jz .rn_usage
    cmp al, ' '
    je .rn_d1
    stosb
    jmp .rn_l1
.rn_d1:
    mov byte [di], 0
.rn_sp2:
    cmp byte [si], ' '
    jne .rn_a2
    inc si
    jmp .rn_sp2
.rn_a2:
    cmp byte [si], 0
    je .rn_usage
    mov di, arg2_buf
.rn_l2:
    lodsb
    test al, al
    jz .rn_d2
    cmp al, ' '
    je .rn_d2
    stosb
    jmp .rn_l2
.rn_d2:
    mov byte [di], 0
    mov dx, arg1_buf
    mov di, arg2_buf
    mov ah, 0x56
    int 0x21
    jc .rn_fail
    mov dx, msg_rn_ok
    mov ah, 0x09
    int 0x21
    jmp main_loop
.rn_usage:
    mov dx, msg_rn_use
    mov ah, 0x09
    int 0x21
    jmp main_loop
.rn_fail:
    mov dx, msg_rn_err
    mov ah, 0x09
    int 0x21
    jmp main_loop

do_setver:
    add si, 6
.sv_skip1:
    cmp byte [si], ' '
    jne .sv_arg1
    inc si
    jmp .sv_skip1
.sv_arg1:
    cmp byte [si], 0
    je .sv_usage
    mov di, arg1_buf
.sv_cp1:
    lodsb
    test al, al
    jz .sv_usage
    cmp al, ' '
    je .sv_done1
    cmp al, 'a'
    jb .sv_st1
    cmp al, 'z'
    ja .sv_st1
    sub al, 32
.sv_st1:
    stosb
    jmp .sv_cp1
.sv_done1:
    mov byte [di], 0
.sv_skip2:
    cmp byte [si], ' '
    jne .sv_arg2
    inc si
    jmp .sv_skip2
.sv_arg2:
    cmp byte [si], 0
    je .sv_usage
    xor bx, bx
.sv_maj:
    lodsb
    cmp al, '.'
    je .sv_min_start
    sub al, '0'
    cmp al, 9
    ja .sv_usage
    imul bx, 10
    add bl, al
    jmp .sv_maj
.sv_min_start:
    mov dl, bl
    xor bx, bx
.sv_min:
    lodsb
    test al, al
    jz .sv_ver_ok
    cmp al, ' '
    je .sv_ver_ok
    sub al, '0'
    cmp al, 9
    ja .sv_usage
    imul bx, 10
    add bl, al
    jmp .sv_min
.sv_ver_ok:
    mov dh, bl
    push dx
    mov ax, 0x30FF
    mov bx, dx
    int 0x21
    pop dx
    mov dx, msg_sv_ok
    mov ah, 0x09
    int 0x21
    jmp main_loop
.sv_usage:
    mov dx, msg_sv_use
    mov ah, 0x09
    int 0x21
    jmp main_loop

do_shutdown:
    mov dx, msg_shutdown_menu
    mov ah, 0x09
    int 0x21
    mov dx, shutdown_input
    mov ah, 0x0A
    int 0x21
    mov dx, msg_crlf
    mov ah, 0x09
    int 0x21
    mov cl, [shutdown_input + 1]
    test cl, cl
    jz do_shutdown
    mov si, shutdown_input + 2
    mov al, [si]
    or al, 0x20
    cmp al, 's'
    je .do_shutdown_now
    cmp al, 'r'
    je .do_restart_now
    cmp al, 'c'
    je main_loop
    jmp do_shutdown

.do_shutdown_now:
    mov dx, msg_shutting_down
    mov ah, 0x09
    int 0x21
    mov ax, 0x5301
    xor bx, bx
    int 0x15
    mov ax, 0x5307
    mov bx, 0x0001
    mov cx, 0x0003
    int 0x15
    jc .shutdown_fail
    mov dx, msg_power_off
    mov ah, 0x09
    int 0x21
    cli
    hlt
.shutdown_fail:
    mov dx, msg_shutdown_fail
    mov ah, 0x09
    int 0x21
    jmp main_loop

.do_restart_now:
    mov dx, msg_restarting
    mov ah, 0x09
    int 0x21
    mov ax, 0x5301
    xor bx, bx
    int 0x15
    mov ax, 0x5307
    mov bx, 0x0001
    mov cx, 0x0002
    int 0x15
    mov dx, 0x0CF9
    mov al, 0x0E
    out dx, al
    mov al, 0x0F
    out dx, al
    mov ax, 0x0000
    mov ds, ax
    jmp 0xFFFF:0x0000

do_exit:
    mov dx, msg_bye
    mov ah, 0x09
    int 0x21
.halt:
    cli
    hlt
    jmp .halt

; ==========================================
; Запуск через START.EXE
; ==========================================

do_launch_via_start:
    mov di, start_cmd_tail + 1
    mov byte [di], ' '
    inc di
    mov cx, 1
.copy_all:
    lodsb
    test al, al
    jz .done_copy
    stosb
    inc cx
    cmp cx, 125
    jb .copy_all
.done_copy:
    mov byte [di], 13
    mov [start_cmd_tail], cl
    mov ax, cs
    mov [start_epb_cmd_seg], ax
    mov [start_epb_fcb1_seg], ax
    mov [start_epb_fcb2_seg], ax
    mov word [start_epb_cmd_off], start_cmd_tail
    mov dx, start_exe_name
    mov bx, start_epb
    mov ax, 0x4B00
    int 0x21
    push cs
    pop ds
    push cs
    pop es
    jc .start_missing
    jmp main_loop
.start_missing:
    mov dx, msg_no_start
    mov ah, 0x09
    int 0x21
    jmp main_loop

; ==========================================
; Вспомогательные функции
; ==========================================

print_prompt:
    mov ah, 0x19
    int 0x21
    add al, 'A'
    mov dl, al
    mov ah, 0x02
    int 0x21
    mov dx, prompt_colon
    mov ah, 0x09
    int 0x21
    mov si, cwd_buf
    mov ah, 0x47
    xor dl, dl
    int 0x21
    jc .end_p
    mov si, cwd_buf
    cmp byte [si], 0
    je .end_p
.lp_p:
    lodsb
    test al, al
    jz .end_p
    mov dl, al
    mov ah, 0x02
    int 0x21
    jmp .lp_p
.end_p:
    mov dx, prompt_gt
    mov ah, 0x09
    int 0x21
    ret

strcmp_cmd:
    push bx
.loop:
    mov al, [si]
    mov bl, [di]
    cmp al, 'A'
    jb .no_low
    cmp al, 'Z'
    ja .no_low
    add al, 32
.no_low:
    test bl, bl
    jz .end_kw
    cmp al, bl
    jne .not_eq
    inc si
    inc di
    jmp .loop
.end_kw:
    cmp al, 0
    je .eq
    cmp al, ' '
    je .eq
.not_eq:
    pop bx
    or al, 1
    ret
.eq:
    pop bx
    xor ax, ax
    ret

strcmp_cd:
    mov al, [si]
    or al, 0x20
    cmp al, 'c'
    jne .ne
    mov al, [si + 1]
    or al, 0x20
    cmp al, 'd'
    jne .ne
    mov al, [si + 2]
    test al, al
    jz .eq
    cmp al, ' '
    je .eq
    cmp al, '.'
    je .eq
    cmp al, '\'
    je .eq
.ne:
    or al, 1
    ret
.eq:
    xor ax, ax
    ret

print_num16:
    xor dx, dx
print_num32:
    push bx
    push cx
    push si
    mov bx, 10
    xor cx, cx
.div_lp:
    push ax
    mov ax, dx
    xor dx, dx
    div bx
    mov si, ax
    pop ax
    div bx
    push dx
    inc cx
    mov dx, si
    mov si, ax
    or si, dx
    jnz .div_lp
.pr_lp:
    pop dx
    add dl, '0'
    mov ah, 0x02
    int 0x21
    loop .pr_lp
    pop si
    pop cx
    pop bx
    ret

; ==========================================
; Данные
; ==========================================

kernel_file     db 'KERNEL.EXE', 0
start_exe_name  db 'START.EXE', 0
wildcard_all    db '*.*', 0
root_slash      db '\', 0
prompt_colon    db ':', '$'
prompt_gt       db ' > ', '$'
msg_crlf        db 13, 10, '$'
msg_kern_miss   db '[CRITICAL ERROR] KERNEL.EXE not found! System halted.', 13, 10, '$'
msg_kern_err    db '[CRITICAL ERROR] KERNEL.EXE init failed! System halted.', 13, 10, '$'
msg_mouse_ok    db '[MOUSE] Mouse driver initialized.', 13, 10, '$'
msg_mouse_no    db '[MOUSE] PS/2 Mouse not detected.', 13, 10, '$'
msg_welcome     db 13, 10, 'Welcome to OS v3.0!', 13, 10, 'Type "help" for commands or enter a 16-bit program name.', 13, 10, 13, 10, '$'
msg_bad_drv     db 'Invalid drive specification.', 13, 10, '$'
msg_no_start    db '[ERROR] START.EXE not found on disk.', 13, 10, '$'
msg_help        db 'Available commands:', 13, 10
                db '  C: | D:                  - Switch active drive', 13, 10
                db '  dir                      - List files and folders', 13, 10
                db '  cd PATH                  - Change directory (cd \, cd ..)', 13, 10
                db '  create file NAME [TEXT]  - Create a file', 13, 10
                db '  create dir  NAME         - Create a directory', 13, 10
                db '  remove NAME              - Delete file or directory', 13, 10
                db '  copy SRC DST             - Copy a file', 13, 10
                db '  ren OLD NEW              - Rename file or directory', 13, 10
                db '  setver MAJOR.MINOR       - Set reported DOS version', 13, 10
                db '  shutdown                 - Open shutdown menu', 13, 10
                db '  cls                      - Clear screen', 13, 10
                db '  ver                      - Show OS and DOS version', 13, 10
                db '  PROGRAM.EXE / .COM       - Launch a 16-bit program', 13, 10
                db '  start PROGRAM            - Same as above', 13, 10, '$'
msg_ver         db 'OS v3.0 (Reported DOS Version: $'
msg_dir_hdr     db 'Directory listing:', 13, 10, '$'
msg_dir_tag     db '  <DIR>', 13, 10, '$'
msg_bytes_lbl   db ' bytes', 13, 10, '$'
msg_no_files    db '  (No files found)', 13, 10, '$'
msg_cd_err      db 'Directory not found.', 13, 10, '$'
msg_cr_use      db 'Usage: create file NAME [text]  OR  create dir NAME', 13, 10, '$'
msg_cr_err      db 'Failed to create file or directory.', 13, 10, '$'
msg_file_ok     db 'File created successfully.', 13, 10, '$'
msg_dir_ok      db 'Directory created successfully.', 13, 10, '$'
msg_rm_use      db 'Usage: remove NAME', 13, 10, '$'
msg_rm_err      db 'File or directory not found.', 13, 10, '$'
msg_rm_ok       db 'Removed successfully.', 13, 10, '$'
msg_cp_use      db 'Usage: copy SRC DST', 13, 10, '$'
msg_cp_err      db 'Copy failed.', 13, 10, '$'
msg_cp_ok       db 'File copied successfully.', 13, 10, '$'
msg_rn_use      db 'Usage: ren OLD NEW', 13, 10, '$'
msg_rn_err      db 'Rename failed.', 13, 10, '$'
msg_rn_ok       db 'Renamed successfully.', 13, 10, '$'
msg_sv_use      db 'Usage: setver MAJOR.MINOR (e.g. setver 3.30)', 13, 10, '$'
msg_sv_ok       db 'DOS version updated.', 13, 10, '$'
msg_shutdown_menu db 13, 10, 'Shutdown options:', 13, 10
                db '  S - Shutdown (power off)', 13, 10
                db '  R - Restart', 13, 10
                db '  C - Cancel', 13, 10
                db 'Choose option: $'
msg_shutting_down db 'Shutting down system...', 13, 10, '$'
msg_restarting    db 'Restarting system...', 13, 10, '$'
msg_power_off     db 'You can now turn off your computer.', 13, 10, '$'
msg_shutdown_fail db 'Shutdown not supported by BIOS.', 13, 10, '$'
msg_bye         db 'System halted. You can turn off your computer.', 13, 10, '$'

cmd_help        db 'help', 0
cmd_cls         db 'cls', 0
cmd_ver         db 'ver', 0
cmd_dir         db 'dir', 0
cmd_cd          db 'cd', 0
cmd_create      db 'create', 0
cmd_remove      db 'remove', 0
cmd_copy        db 'copy', 0
cmd_ren         db 'ren', 0
cmd_setver      db 'setver', 0
cmd_shutdown    db 'shutdown', 0
cmd_exit        db 'exit', 0
cmd_start       db 'start', 0

exec_param_block:
    dw 0
    dw empty_cmd_tail
epb_cmd_seg     dw 0
    dw fcb1_dummy
epb_fcb1_seg    dw 0
    dw fcb2_dummy
epb_fcb2_seg    dw 0

start_epb:
    dw 0
start_epb_cmd_off   dw 0
start_epb_cmd_seg   dw 0
    dw fcb1_dummy
start_epb_fcb1_seg  dw 0
    dw fcb2_dummy
start_epb_fcb2_seg  dw 0

empty_cmd_tail  db 0, 13
fcb1_dummy      times 16 db 0
fcb2_dummy      times 16 db 0
start_cmd_tail  times 128 db 0
cmd_input       db 120, 0
                times 122 db 0
cwd_buf         times 64 db 0
dta_buf         times 64 db 0
arg1_buf        times 32 db 0
arg2_buf        times 32 db 0
text_buf        times 256 db 0
text_len        dw 0
copy_buf        times 4096 db 0
src_handle      dw 0
dst_handle      dw 0
bytes_read      dw 0
shutdown_input  db 2, 0
                times 3 db 0