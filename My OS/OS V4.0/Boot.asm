[BITS 16]
[ORG 0x7C00]
; ==========================================
; OS v4.0 - Bootloader + Mini-DOS Kernel
; ==========================================
start:
    cli
    cld
    xor ax, ax
    mov ds, ax
    mov es, ax
    mov fs, ax
    mov gs, ax
    mov ss, ax
    mov sp, 0x7000
    sti
    mov [boot_drive], dl
    mov [active_bios_drv], dl
    mov byte [cur_drive_idx], 2
    ; Сброс видео
    mov ax, 0x0003
    int 0x10
    ; Сброс диска
    xor ax, ax
    mov dl, [boot_drive]
    int 0x13
    ; Определяем тип загрузки
    cmp byte [boot_drive], 0x80
    jb boot_from_iso
    cmp byte [boot_drive], 0x8F
    jbe try_vhd_or_hybrid_iso
    jmp boot_from_iso

; ==========================================
; БАЗОВЫЕ ФУНКЦИИ (сектор 0)
; ==========================================
read_sectors_safe:
    push bx
    push cx
    push dx
    push si
    mov cx, 3
.retry:
    push cx
    mov byte [dap], 0x10
    mov byte [dap + 1], 0x00
    mov dword [dap_lba + 4], 0
    mov si, dap
    mov ah, 0x42
    mov dl, [active_bios_drv]
    int 0x13
    pop cx
    jnc .read_ok
    push cx
    xor ax, ax
    mov dl, [active_bios_drv]
    int 0x13
    pop cx
    loop .retry
    pop si
    pop dx
    pop cx
    pop bx
    stc
    ret
.read_ok:
    pop si
    pop dx
    pop cx
    pop bx
    clc
    ret

write_sectors_safe:
    push bx
    push cx
    push dx
    push si
    mov byte [dap], 0x10
    mov byte [dap + 1], 0x00
    mov dword [dap_lba + 4], 0
    mov si, dap
    mov ax, 0x4300
    mov dl, [active_bios_drv]
    int 0x13
    pop si
    pop dx
    pop cx
    pop bx
    ret

bios_print:
    mov ah, 0x0E
.loop:
    lodsb
    test al, al
    jz .done
    int 0x10
    jmp .loop
.done:
    ret

disk_error:
    mov si, msg_err_disk
    call bios_print
    jmp halt_cpu

file_not_found:
    mov si, msg_err_file
    call bios_print
halt_cpu:
    cli
    hlt
    jmp halt_cpu

; Данные загрузчика
boot_drive      db 0
active_bios_drv db 0
is_vhd_mode     db 0
active_fs_type  db 0
cur_drive_idx   db 2
msg_err_disk    db '[BOOT ERROR] Disk read error!', 13, 10, 0
msg_err_file    db '[BOOT ERROR] OS.COM not found!', 13, 10, 0
align 4
dap:
    db 0x10
    db 0
dap_count:
    dw 1
dap_off:
    dw 0
dap_seg:
    dw 0
dap_lba:
    dq 0
times 510 - ($ - $$) db 0
dw 0xAA55

; ==========================================
; Сектор 1+ (0x7E00)
; ==========================================
target_os_iso   db 'OS.COM;1'
target_os_fat   db 'OS      COM'
msg_iso         db '[BOOT] Booting from CD-ROM...', 13, 10, 0
msg_vhd         db '[BOOT] Booting from hard disk...', 13, 10, 0
msg_ok          db '[BOOT] Launching OS v4.0...', 13, 10, 0

; ==========================================
; Загрузка с CD-ROM (ISO 9660)
; ==========================================
boot_from_iso:
    mov byte [is_vhd_mode], 0
    mov byte [active_fs_type], 0
    mov si, msg_iso
    call bios_print
    mov dword [dap_lba], 16
    mov word [dap_count], 1
    mov word [dap_off], 0x9C00
    mov word [dap_seg], 0x0000
    call read_sectors_safe
    jc disk_error
    mov eax, [0x9C9E]
    mov [iso_root_lba], eax
    mov [dap_lba], eax
    mov word [dap_count], 1
    mov word [dap_off], 0x9C00
    mov word [dap_seg], 0x0000
    call read_sectors_safe
    jc disk_error
    mov si, target_os_iso
    mov cx, 8
    call find_iso_file
    jc file_not_found
    add ecx, 2047
    shr ecx, 11
    mov [dap_lba], eax
    mov [dap_count], cx
    mov word [dap_off], 0x0100
    mov word [dap_seg], 0x1000
    call read_sectors_safe
    jc disk_error
    jmp launch_os

; ==========================================
; Загрузка с HDD/VHD/Hybrid ISO
; ==========================================
try_vhd_or_hybrid_iso:
    mov dword [dap_lba], 1
    mov word [dap_count], 15
    mov word [dap_off], 0x7E00
    mov word [dap_seg], 0x0000
    call read_sectors_safe
    jc disk_error
    mov dword [dap_lba], 64
    mov word [dap_count], 1
    mov word [dap_off], 0x9C00
    mov word [dap_seg], 0x0000
    call read_sectors_safe
    jc .is_fat16
    cmp dword [0x9C01], 'CD00'
    jne .is_fat16
    mov byte [is_vhd_mode], 2
    mov byte [active_fs_type], 2
    mov si, msg_iso
    call bios_print
    mov eax, [0x9C9E]
    mov [iso_root_lba], eax
    shl eax, 2
    mov [dap_lba], eax
    mov word [dap_count], 4
    mov word [dap_off], 0x9C00
    mov word [dap_seg], 0x0000
    call read_sectors_safe
    jc disk_error
    mov si, target_os_iso
    mov cx, 8
    call find_iso_file
    jc file_not_found
    shl eax, 2
    add ecx, 511
    shr ecx, 9
    mov [dap_lba], eax
    mov [dap_count], cx
    mov word [dap_off], 0x0100
    mov word [dap_seg], 0x1000
    call read_sectors_safe
    jc disk_error
    jmp launch_os
.is_fat16:
    mov byte [is_vhd_mode], 1
    mov byte [active_fs_type], 1
    mov si, msg_vhd
    call bios_print
    mov dword [dap_lba], 0
    mov word [dap_count], 1
    mov word [dap_off], 0x0500
    mov word [dap_seg], 0x0000
    call read_sectors_safe
    jc disk_error
    mov eax, [0x06C6]
    test eax, eax
    jnz .got_part_lba
    mov eax, 1
.got_part_lba:
    mov [c_part_lba], eax
    mov [dap_lba], eax
    mov word [dap_count], 1
    mov word [dap_off], 0x0500
    mov word [dap_seg], 0x0000
    call read_sectors_safe
    jc disk_error
    mov al, [0x050D]
    mov [fat_spc], al
    mov ax, [0x050E]
    add ax, [c_part_lba]
    mov [fat_lba], ax
    movzx cx, byte [0x0510]
    mov ax, [0x0516]
    mov [fat_sec_cnt], ax
    mul cx
    add ax, [fat_lba]
    mov [root_lba], ax
    mov ax, [0x0511]
    shr ax, 4
    add ax, [root_lba]
    mov [data_lba], ax
    movzx eax, word [fat_lba]
    mov [dap_lba], eax
    mov word [dap_count], 32
    mov word [dap_off], 0x0000
    mov word [dap_seg], 0x3000
    call read_sectors_safe
    jc disk_error
    movzx eax, word [root_lba]
    mov [dap_lba], eax
    mov word [dap_count], 16
    mov word [dap_off], 0x9C00
    mov word [dap_seg], 0x0000
    call read_sectors_safe
    jc disk_error
    mov si, target_os_fat
    call find_fat_file
    jc file_not_found
    mov bx, 0x1000
    mov di, 0x0100
    call load_fat_chain

; ==========================================
; Запуск OS
; ==========================================
launch_os:
.flush_kbd:
    mov ah, 0x01
    int 0x16
    jz .kbd_clean
    xor ax, ax
    int 0x16
    jmp .flush_kbd
.kbd_clean:
    call install_mini_dos
    mov si, msg_ok
    call bios_print
    mov ax, 0x1000
    mov ds, ax
    mov es, ax
    mov fs, ax
    mov gs, ax
    mov ss, ax
    mov sp, 0xFFFE
    jmp 0x1000:0x0100

; ==========================================
; Синхронизация FAT с диском
; ==========================================
sync_fat_to_disk:
    push eax
    push ecx
    mov eax, [cur_dir_lba]
    test eax, eax
    jnz .wr_dir
    movzx eax, word [root_lba]
.wr_dir:
    mov [dap_lba], eax
    mov word [dap_count], 16
    mov word [dap_off], 0x9C00
    mov word [dap_seg], 0x0000
    call write_sectors_safe
    movzx eax, word [fat_lba]
    mov [dap_lba], eax
    mov word [dap_count], 32
    mov word [dap_off], 0x0000
    mov word [dap_seg], 0x3000
    call write_sectors_safe
    movzx eax, word [fat_lba]
    movzx ecx, word [fat_sec_cnt]
    add eax, ecx
    mov [dap_lba], eax
    mov word [dap_count], 32
    mov word [dap_off], 0x0000
    mov word [dap_seg], 0x3000
    call write_sectors_safe
    pop ecx
    pop eax
    ret

; ==========================================
; Поиск файлов в ISO 9660 и FAT16
; ==========================================
find_iso_file:
    sub cx, 2
    mov bx, 0x9C00
.loop:
    movzx dx, byte [bx]
    test dx, dx
    jz .fail
    movzx ax, byte [bx + 32]
    cmp ax, cx
    je .cmp_name
    sub ax, 2
    cmp ax, cx
    jne .next
.cmp_name:
    push si
    push di
    push cx
    lea di, [bx + 33]
    repe cmpsb
    pop cx
    pop di
    pop si
    je .found
.next:
    add bx, dx
    cmp bx, 0xA400
    jb .loop
.fail:
    add cx, 2
    stc
    ret
.found:
    add cx, 2
    mov eax, [bx + 2]
    mov ecx, [bx + 10]
    clc
    ret

find_fat_file:
    mov bx, 0x9C00
.loop:
    cmp byte [bx], 0
    je .fail
    cmp byte [bx], 0xE5
    je .next
    push si
    push di
    mov di, bx
    mov cx, 11
    repe cmpsb
    pop di
    pop si
    je .found
.next:
    add bx, 32
    cmp bx, 0xBC00
    jb .loop
.fail:
    stc
    ret
.found:
    mov ax, [bx + 26]
    mov ecx, [bx + 28]
    clc
    ret

load_fat_chain:
    mov [chain_seg], bx
    mov [chain_off], di
.cluster_loop:
    cmp ax, 0xFFF8
    jae .done
    cmp ax, 2
    jb .done
    push ax
    sub ax, 2
    movzx cx, byte [fat_spc]
    mul cx
    add ax, [data_lba]
    movzx eax, ax
    mov [dap_lba], eax
    movzx cx, byte [fat_spc]
    mov [dap_count], cx
    mov ax, [chain_off]
    mov [dap_off], ax
    mov ax, [chain_seg]
    mov [dap_seg], ax
    call read_sectors_safe
    movzx ax, byte [fat_spc]
    shl ax, 9
    add [chain_off], ax
    jnc .no_seg_wrap
    add word [chain_seg], 0x1000
.no_seg_wrap:
    pop ax
    push ds
    mov bx, 0x3000
    mov ds, bx
    mov si, ax
    shl si, 1
    mov ax, [si]
    pop ds
    jmp .cluster_loop
.done:
    ret

alloc_fat_cluster:
    push ds
    push bx
    push si
    mov ax, 0x3000
    mov ds, ax
    mov bx, 2
.scan:
    mov si, bx
    shl si, 1
    cmp word [si], 0x0000
    je .found
    inc bx
    cmp bx, 16000
    jb .scan
    pop si
    pop bx
    pop ds
    stc
    ret
.found:
    mov word [si], 0xFFFF
    mov ax, bx
    pop si
    pop bx
    pop ds
    clc
    ret

to_fat83:
    push es
    push ax
    push cx
    push di
    xor ax, ax
    mov es, ax
    mov di, fat_name_buf
    mov cx, 11
    mov al, ' '
    rep stosb
    mov di, fat_name_buf
    xor cx, cx
.fn:
    lodsb
    test al, al
    jz .done
    cmp al, '.'
    je .ext
    cmp al, 'a'
    jb .s1
    cmp al, 'z'
    ja .s1
    sub al, 32
.s1:
    cmp cx, 8
    jae .fn
    stosb
    inc cx
    jmp .fn
.ext:
    mov di, fat_name_buf + 8
    xor cx, cx
.ex:
    lodsb
    test al, al
    jz .done
    cmp al, 'a'
    jb .s2
    cmp al, 'z'
    ja .s2
    sub al, 32
.s2:
    cmp cx, 3
    jae .done
    stosb
    inc cx
    jmp .ex
.done:
    pop di
    pop cx
    pop ax
    pop es
    ret

; ==========================================
; Mini-DOS + PS/2 мышь
; ==========================================
install_mini_dos:
    cli
    xor ax, ax
    mov es, ax
    mov word [es:0x0084], int21_handler
    mov word [es:0x0086], 0x0000
    mov word [es:0x00CC], int33_handler
    mov word [es:0x00CE], 0x0000
    mov word [es:0x01D0], irq12_handler
    mov word [es:0x01D2], 0x0000
    mov ax, 0x4000
    mov es, ax
    xor di, di
    mov cx, 1024
    xor ax, ax
    rep stosw
    call ps2_mouse_init
    sti
    ret

ps2_mouse_init:
    mov byte [mouse_present], 0
    call ps2_wait_write
    mov al, 0xA8
    out 0x64, al
    call ps2_wait_write
    mov al, 0x20
    out 0x64, al
    call ps2_wait_read
    in al, 0x60
    or al, 0x02
    and al, ~0x20
    push ax
    call ps2_wait_write
    mov al, 0x60
    out 0x64, al
    call ps2_wait_write
    pop ax
    out 0x60, al
    mov al, 0xF6
    call ps2_mouse_write
    call ps2_mouse_read
    cmp al, 0xFA
    jne .no_ps2
    mov al, 0xF4
    call ps2_mouse_write
    call ps2_mouse_read
    cmp al, 0xFA
    jne .no_ps2
    in al, 0x21
    and al, ~0x04
    out 0x21, al
    in al, 0xA1
    and al, ~0x10
    out 0xA1, al
    mov byte [mouse_present], 1
    mov byte [mouse_cycle], 0
    mov word [mouse_x], 320
    mov word [mouse_y], 100
.no_ps2:
    ret

ps2_wait_write:
    push cx
    mov cx, 0xFFFF
.lp:
    in al, 0x64
    test al, 0x02
    jz .ok
    loop .lp
.ok:
    pop cx
    ret

ps2_wait_read:
    push cx
    mov cx, 0xFFFF
.lp:
    in al, 0x64
    test al, 0x01
    jnz .ok
    loop .lp
.ok:
    pop cx
    ret

ps2_mouse_write:
    push ax
    call ps2_wait_write
    mov al, 0xD4
    out 0x64, al
    call ps2_wait_write
    pop ax
    out 0x60, al
    ret

ps2_mouse_read:
    call ps2_wait_read
    in al, 0x60
    ret

irq12_handler:
    push ds
    push es
    pusha
    xor ax, ax
    mov ds, ax
    in al, 0x64
    test al, 0x20
    jz .eoi
    in al, 0x60
    mov bl, [mouse_cycle]
    cmp bl, 0
    je .byte0
    cmp bl, 1
    je .byte1
.byte2:
    mov [mouse_pkt + 2], al
    mov byte [mouse_cycle], 0
    mov al, [mouse_pkt]
    and ax, 0x0007
    mov [mouse_btn], ax
    movsx ax, byte [mouse_pkt + 1]
    add ax, [mouse_x]
    cmp ax, 0
    jge .x_min_ok
    xor ax, ax
.x_min_ok:
    cmp ax, 639
    jle .x_max_ok
    mov ax, 639
.x_max_ok:
    mov [mouse_x], ax
    movsx ax, byte [mouse_pkt + 2]
    neg ax
    add ax, [mouse_y]
    cmp ax, 0
    jge .y_min_ok
    xor ax, ax
.y_min_ok:
    cmp ax, 199
    jle .y_max_ok
    mov ax, 199
.y_max_ok:
    mov [mouse_y], ax
    cmp byte [mouse_visible], 1
    jne .eoi
    call draw_text_cursor
    jmp .eoi
.byte0:
    test al, 0x08
    jz .eoi
    mov [mouse_pkt], al
    mov byte [mouse_cycle], 1
    jmp .eoi
.byte1:
    mov [mouse_pkt + 1], al
    mov byte [mouse_cycle], 2
.eoi:
    mov al, 0x20
    out 0xA0, al
    out 0x20, al
    popa
    pop es
    pop ds
    iret

draw_text_cursor:
    mov ax, 0xB800
    mov es, ax
    mov di, [old_cursor_off]
    cmp di, 0xFFFF
    je .draw_new
    mov al, [old_cursor_attr]
    mov [es:di + 1], al
.draw_new:
    mov ax, [mouse_y]
    shr ax, 3
    mov bx, 160
    mul bx
    mov bx, [mouse_x]
    shr bx, 3
    shl bx, 1
    add ax, bx
    mov di, ax
    mov [old_cursor_off], di
    mov al, [es:di + 1]
    mov [old_cursor_attr], al
    xor al, 0x7F
    and al, 0x7F
    mov [es:di + 1], al
    ret

int33_handler:
    push ds
    push si
    xor si, si
    mov ds, si
    cmp byte [mouse_present], 1
    jne .no_mouse
    cmp ax, 0x0000
    je .fn_reset
    cmp ax, 0x0001
    je .fn_show
    cmp ax, 0x0002
    je .fn_hide
    cmp ax, 0x0003
    je .fn_status
    cmp ax, 0x0004
    je .fn_setpos
    jmp .done
.fn_reset:
    mov word [mouse_x], 320
    mov word [mouse_y], 100
    mov word [mouse_btn], 0
    mov word [old_cursor_off], 0xFFFF
    mov ax, 0xFFFF
    mov bx, 3
    jmp .done
.fn_show:
    mov byte [mouse_visible], 1
    call draw_text_cursor
    jmp .done
.fn_hide:
    mov byte [mouse_visible], 0
    jmp .done
.fn_status:
    mov bx, [mouse_btn]
    mov cx, [mouse_x]
    mov dx, [mouse_y]
    jmp .done
.fn_setpos:
    mov [mouse_x], cx
    mov [mouse_y], dx
    jmp .done
.no_mouse:
    xor ax, ax
.done:
    pop si
    pop ds
    iret

; ==========================================
; INT 21h handler
; ==========================================
int21_handler:
    sti
    cmp ah, 0x02
    je .print_char
    cmp ah, 0x09
    je .print_str
    cmp ah, 0x0A
    je .read_line
    cmp ah, 0x0E
    je .set_drive
    cmp ah, 0x19
    je .get_drive
    cmp ah, 0x1A
    je .set_dta
    cmp ah, 0x30
    je .get_dos_ver
    cmp ah, 0x39
    je .mkdir_any
    cmp ah, 0x3A
    je .rmdir_any
    cmp ah, 0x3B
    je .chdir_all
    cmp ah, 0x3C
    je .creat_any
    cmp ah, 0x3D
    je .open_all
    cmp ah, 0x3E
    je .close_all
    cmp ah, 0x3F
    je .read_all
    cmp ah, 0x40
    je .write_all
    cmp ah, 0x41
    je .unlink_any
    cmp ah, 0x47
    je .getcwd_iso
    cmp ah, 0x4A
    je .ok_iret
    cmp ah, 0x4B
    je .exec_prog
    cmp ah, 0x4D
    je .ret_code
    cmp ah, 0x4C
    je .prog_exit
    cmp ah, 0x4E
    je .find_first
    cmp ah, 0x4F
    je .find_next
    cmp ah, 0x56
    je .rename_any
    stc
    retf 2

.hide_cursor_temp:
    push ds
    push es
    push ax
    push di
    xor ax, ax
    mov ds, ax
    mov di, [old_cursor_off]
    cmp di, 0xFFFF
    je .hct_done
    mov ax, 0xB800
    mov es, ax
    mov al, [old_cursor_attr]
    mov [es:di + 1], al
    mov word [old_cursor_off], 0xFFFF
.hct_done:
    pop di
    pop ax
    pop es
    pop ds
    ret

.print_char:
    call .hide_cursor_temp
    push ax
    mov al, dl
    mov ah, 0x0E
    int 0x10
    pop ax
    push ds
    push es
    push ax
    push bx
    push dx
    push di
    xor ax, ax
    mov ds, ax
    cmp byte [mouse_visible], 1
    jne .pc_end
    call draw_text_cursor
.pc_end:
    pop di
    pop dx
    pop bx
    pop ax
    pop es
    pop ds
    iret

.print_str:
    call .hide_cursor_temp
    push ax
    push si
    mov si, dx
.ps_loop:
    lodsb
    cmp al, '$'
    je .ps_done
    mov ah, 0x0E
    int 0x10
    jmp .ps_loop
.ps_done:
    pop si
    pop ax
    push ds
    push es
    push ax
    push bx
    push dx
    push di
    xor ax, ax
    mov ds, ax
    cmp byte [mouse_visible], 1
    jne .ps_end
    call draw_text_cursor
.ps_end:
    pop di
    pop dx
    pop bx
    pop ax
    pop es
    pop ds
    iret

.read_line:
    push bx
    push cx
    push si
    mov si, dx
    movzx cx, byte [si]
    dec cx
    xor bx, bx
.rl_loop:
    xor ax, ax
    int 0x16
    cmp al, 13
    je .rl_done
    cmp al, 8
    je .rl_bs
    cmp bx, cx
    jae .rl_loop
    mov [si + bx + 2], al
    inc bx
    mov ah, 0x0E
    int 0x10
    jmp .rl_loop
.rl_bs:
    test bx, bx
    jz .rl_loop
    dec bx
    mov ah, 0x0E
    mov al, 8
    int 0x10
    mov al, ' '
    int 0x10
    mov al, 8
    int 0x10
    jmp .rl_loop
.rl_done:
    mov byte [si + bx + 2], 13
    mov [si + 1], bl
    pop si
    pop cx
    pop bx
    iret

; ==========================================
; SET DRIVE (v4.0: РЕАЛЬНЫЙ опрос дисков)
; CF=0 — диск существует и читается
; CF=1 — диска нет / не читается / не FAT16
; ==========================================
.set_drive:
    push ds
    push es
    pusha
    xor ax, ax
    mov ds, ax
    mov es, ax
    mov [req_drive_idx], dl
    cmp dl, 26
    jae .sd_invalid
    cmp dl, 2
    je .sd_boot                 ; C: — загрузочный том, он всегда реален
    jb .sd_invalid              ; A:/B: (FAT12) не поддерживаем — не притворяемся

    ; --- D:, E:, F:... -> физические HDD ---
    mov al, dl
    sub al, 3                   ; D:->0, E:->1, ...
    mov bl, [boot_drive]
    cmp bl, 0x80
    jb .sd_num_ok
    cmp bl, 0x8F
    ja .sd_num_ok
    inc al                      ; загрузились с HDD: C:=0x80, значит D:=0x81
.sd_num_ok:
    add al, 0x80
    mov [probe_drv], al

    ; 1) Спрашиваем BIOS: диск физически существует?
    mov ah, 0x15
    mov dl, al
    push ds
    push es
    int 0x13
    pop es
    pop ds
    jc .sd_invalid
    cmp ah, 3                   ; 3 = fixed disk
    jne .sd_invalid

    ; 2) Реально читаем LBA 0 (MBR) этого диска
    mov al, [active_bios_drv]
    mov [saved_bios_drv], al
    mov al, [probe_drv]
    mov [active_bios_drv], al
    mov dword [dap_lba], 0
    mov word [dap_count], 1
    mov word [dap_off], 0x0500
    mov word [dap_seg], 0x0000
    call read_sectors_safe
    xor ax, ax
    mov ds, ax
    mov es, ax
    jc .sd_restore_fail
    cmp word [0x06FE], 0xAA55
    jne .sd_restore_fail

    ; 3) Ищем FAT16-раздел в таблице разделов
    mov bx, 0x06BE              ; 0x0500 + 0x1BE
    mov cx, 4
.sd_part_loop:
    mov al, [bx + 4]
    cmp al, 0x04                ; FAT16 <32M
    je .sd_part_found
    cmp al, 0x06                ; FAT16 BIGDOS
    je .sd_part_found
    cmp al, 0x0E                ; FAT16 LBA
    je .sd_part_found
    add bx, 16
    loop .sd_part_loop

    ; Раздела нет — вдруг superfloppy (VBR прямо в LBA 0)?
    cmp dword [0x0536], 'FAT1'
    jne .sd_try_lba1
    cmp byte [0x053A], '6'
    jne .sd_try_lba1
    mov dword [probe_part_lba], 0
    jmp .sd_vbr_check

.sd_try_lba1:                   ; совместимость со старым fallback (VBR в LBA 1)
    mov dword [dap_lba], 1
    mov word [dap_count], 1
    mov word [dap_off], 0x0500
    mov word [dap_seg], 0x0000
    call read_sectors_safe
    xor ax, ax
    mov ds, ax
    mov es, ax
    jc .sd_restore_fail
    mov dword [probe_part_lba], 1
    jmp .sd_vbr_check

.sd_part_found:
    mov eax, [bx + 8]           ; стартовый LBA раздела
    test eax, eax
    jz .sd_restore_fail
    mov [probe_part_lba], eax
    mov [dap_lba], eax
    mov word [dap_count], 1
    mov word [dap_off], 0x0500
    mov word [dap_seg], 0x0000
    call read_sectors_safe
    xor ax, ax
    mov ds, ax
    mov es, ax
    jc .sd_restore_fail

.sd_vbr_check:
    cmp word [0x06FE], 0xAA55
    jne .sd_restore_fail
    cmp dword [0x0536], 'FAT1'
    jne .sd_restore_fail
    cmp byte [0x053A], '6'
    jne .sd_restore_fail

    ; --- Диск СУЩЕСТВУЕТ и ЧИТАЕТСЯ: только теперь переключаем ---
    mov al, [req_drive_idx]
    mov [cur_drive_idx], al
    mov byte [virtual_cwd], 0
    mov byte [in_ram_dir], 0
    mov dword [cur_dir_lba], 0
    mov byte [active_fs_type], 1
    mov eax, [probe_part_lba]
    mov [d_part_lba], eax
    mov [dap_lba], eax
    jmp .setup_fat_from_vbr

.sd_boot:                        ; C: — возврат на загрузочный том
    mov byte [cur_drive_idx], 2
    mov byte [virtual_cwd], 0
    mov byte [in_ram_dir], 0
    mov dword [cur_dir_lba], 0
    mov al, [boot_drive]
    mov [active_bios_drv], al
    mov al, [is_vhd_mode]
    mov [active_fs_type], al
    cmp al, 1
    je .reload_c_fat
    mov eax, [iso_root_lba]
    mov word [dap_count], 1
    cmp byte [active_fs_type], 2  ; hybrid ISO: сектор 2048 = 4 x 512
    jne .sd_boot_iso
    shl eax, 2
    mov word [dap_count], 4
.sd_boot_iso:
    mov [dap_lba], eax
    mov word [dap_off], 0x9C00
    mov word [dap_seg], 0x0000
    call read_sectors_safe
    jmp .sd_done

.reload_c_fat:
    mov eax, [c_part_lba]
    mov [dap_lba], eax
    mov word [dap_count], 1
    mov word [dap_off], 0x0500
    mov word [dap_seg], 0x0000
    call read_sectors_safe
    xor ax, ax
    mov ds, ax
    mov es, ax

.setup_fat_from_vbr:
    mov eax, [dap_lba]
    mov [cur_part_lba], eax
    mov al, [0x050D]
    mov [fat_spc], al
    mov ax, [0x050E]
    add ax, [cur_part_lba]
    mov [fat_lba], ax
    movzx cx, byte [0x0510]
    mov ax, [0x0516]
    mov [fat_sec_cnt], ax
    mul cx
    add ax, [fat_lba]
    mov [root_lba], ax
    mov ax, [0x0511]
    shr ax, 4
    add ax, [root_lba]
    mov [data_lba], ax
    movzx eax, word [fat_lba]
    mov [dap_lba], eax
    mov word [dap_count], 32
    mov word [dap_off], 0x0000
    mov word [dap_seg], 0x3000
    call read_sectors_safe
    movzx eax, word [root_lba]
    mov [dap_lba], eax
    mov word [dap_count], 16
    mov word [dap_off], 0x9C00
    mov word [dap_seg], 0x0000
    call read_sectors_safe

.sd_done:
    popa
    pop es
    pop ds
    mov al, 26
    clc
    retf 2                      ; retf 2 (не iret!) — чтобы CF дошёл до вызывающего

.sd_restore_fail:
    mov al, [saved_bios_drv]    ; откат: старый диск остаётся активным
    mov [active_bios_drv], al
.sd_invalid:
    popa
    pop es
    pop ds
    mov al, 26
    stc
    retf 2

.get_drive:
    push ds
    xor ax, ax
    mov ds, ax
    mov al, [cur_drive_idx]
    pop ds
    iret

.set_dta:
    push ds
    push ax
    mov ax, ds
    xor bx, bx
    mov ds, bx
    mov [dta_off], dx
    mov [dta_seg], ax
    pop ax
    pop ds
    iret

.get_dos_ver:
    push ds
    xor cx, cx
    mov ds, cx
    cmp al, 0xFF
    je .set_dos_ver
    mov al, [os_ver_major]
    mov ah, [os_ver_minor]
    xor bx, bx
    pop ds
    iret
.set_dos_ver:
    mov [os_ver_major], bl
    mov [os_ver_minor], bh
    pop ds
    iret

.rename_any:
    push ds
    push es
    pusha
    push ds
    xor ax, ax
    mov ds, ax
    mov al, [active_fs_type]
    pop ds
    cmp al, 1
    jne .ren_fail
    mov si, dx
    call to_fat83
    push es
    push di
    xor ax, ax
    mov ds, ax
    mov es, ax
    mov bx, 0x9C00
.ren_loop:
    cmp byte [bx], 0
    je .ren_not_found
    cmp byte [bx], 0xE5
    je .ren_next
    mov si, fat_name_buf
    mov di, bx
    mov cx, 11
    repe cmpsb
    je .ren_found
.ren_next:
    add bx, 32
    cmp bx, 0xBC00
    jb .ren_loop
.ren_not_found:
    pop di
    pop es
    jmp .ren_fail
.ren_found:
    pop si
    pop ds
    call to_fat83
    xor ax, ax
    mov ds, ax
    mov es, ax
    mov si, fat_name_buf
    mov di, bx
    mov cx, 11
    rep movsb
    call sync_fat_to_disk
    popa
    pop es
    pop ds
    clc
    retf 2
.ren_fail:
    popa
    pop es
    pop ds
    stc
    retf 2

; ==========================================
; MKDIR / CREATE
; ==========================================
.mkdir_any:
    mov bl, 0x10
    jmp .create_common
.creat_any:
    mov bl, 0x20
.create_common:
    push ds
    push es
    push cx
    push si
    push di
    push bx                     ; СОХРАНЯЕМ BL (атрибут файл/папка)
    mov si, dx
    mov di, si
.scan_sl:
    lodsb
    test al, al
    jz .got_nm
    cmp al, '\'
    jne .scan_sl
    mov di, si
    jmp .scan_sl
.got_nm:
    mov si, di
    cmp byte [si], 0
    je .cr_err
    push ds
    xor ax, ax
    mov ds, ax
    mov al, [active_fs_type]
    pop ds
    cmp al, 1
    je .create_on_fat16
    ; RAM-диск
    mov ax, 0x4000
    mov es, ax
    xor di, di
    mov cx, 64
.find_ram_sl:
    cmp byte [es:di], 0
    je .ram_sl_ok
    add di, 32
    loop .find_ram_sl
    jmp .cr_err
.ram_sl_ok:
    pop bx                      ; ВОССТАНАВЛИВАЕМ BL
    mov byte [es:di], 1
    mov [es:di + 1], bl
    mov dword [es:di + 2], 0
    push ds
    xor ax, ax
    mov ds, ax
    mov ax, [ram_data_ptr]
    mov [es:di + 6], ax
    add word [ram_data_ptr], 512
    pop ds
    push di
    add di, 8
    mov cx, 15
.cp_rn:
    lodsb
    test al, al
    jz .pz_rn
    stosb
    loop .cp_rn
.pz_rn:
    mov byte [es:di], 0
    pop di
    mov ax, di
    shr ax, 5
    add ax, 10
    jmp .cr_done
.create_on_fat16:
    call to_fat83
    xor ax, ax
    mov ds, ax
    mov es, ax
    mov di, 0x9C00
.fat_sl_loop:
    cmp byte [di], 0x00
    je .fat_sl_found
    cmp byte [di], 0xE5
    je .fat_sl_found
    add di, 32
    cmp di, 0xBC00
    jb .fat_sl_loop
    jmp .cr_err
.fat_sl_found:
    xor ax, ax
    pop bx                      ; ВОССТАНАВЛИВАЕМ BL
    cmp bl, 0x10
    jne .fat_fill_dir
    call alloc_fat_cluster
    jc .cr_err
.fat_fill_dir:
    push ax
    mov si, fat_name_buf
    push di
    mov cx, 11
    rep movsb
    pop di
    mov [di + 11], bl
    mov byte [di + 12], 0
    mov word [di + 22], (8 << 11) | (10 << 5)
    mov word [di + 24], ((2026 - 1980) << 9) | (12 << 5) | 2
    pop ax
    mov [di + 26], ax
    mov dword [di + 28], 0
    cmp bl, 0x10
    jne .fat_save_now
    push di
    push ax
    mov di, 0x0500
    mov cx, 256
    xor ax, ax
    rep stosw
    pop ax
    push ax
    mov dword [0x0500], '.   '
    mov dword [0x0504], '    '
    mov dword [0x0508], '   '
    mov byte [0x050B], 0x10
    mov [0x051A], ax
    mov dword [0x0520], '..  '
    mov dword [0x0524], '    '
    mov dword [0x0528], '   '
    mov byte [0x052B], 0x10
    mov word [0x053A], 0
    sub ax, 2
    movzx cx, byte [fat_spc]
    mul cx
    add ax, [data_lba]
    movzx eax, ax
    mov [dap_lba], eax
    movzx cx, byte [fat_spc]
    mov [dap_count], cx
    mov word [dap_off], 0x0500
    mov word [dap_seg], 0x0000
    call write_sectors_safe
    pop ax
    pop di
.fat_save_now:
    call sync_fat_to_disk
    mov ax, di
    sub ax, 0x9C00
    shr ax, 5
    add ax, 200
.cr_done:
    pop di
    pop si
    pop cx
    pop es
    pop ds
    clc
    retf 2
.cr_err:
    pop bx
    pop di
    pop si
    pop cx
    pop es
    pop ds
    stc
    retf 2

.rmdir_any:
    mov bl, 0x10
    jmp .del_common
.unlink_any:
    mov bl, 0x20
.del_common:
    push ds
    push es
    push cx
    push si
    push di
    mov si, dx
    push ds
    xor ax, ax
    mov ds, ax
    mov al, [active_fs_type]
    pop ds
    cmp al, 1
    je .del_on_fat16
    mov ax, 0x4000
    mov es, ax
    xor di, di
    mov cx, 64
.dr_lp:
    cmp byte [es:di], 1
    jne .dr_nx
    cmp [es:di + 1], bl
    jne .dr_nx
    push si
    push di
    add di, 8
    call strcmp_nocase
    pop di
    pop si
    je .dr_ok
.dr_nx:
    add di, 32
    loop .dr_lp
    jmp .del_err
.dr_ok:
    mov byte [es:di], 0
    jmp .del_done
.del_on_fat16:
    call to_fat83
    xor ax, ax
    mov ds, ax
    mov es, ax
    mov di, 0x9C00
.df_lp:
    cmp byte [di], 0
    je .del_err
    cmp byte [di], 0xE5
    je .df_nx
    test byte [di + 11], bl
    jz .df_nx
    mov si, fat_name_buf
    push di
    mov cx, 11
    repe cmpsb
    pop di
    je .df_ok
.df_nx:
    add di, 32
    cmp di, 0xBC00
    jb .df_lp
    jmp .del_err
.df_ok:
    mov byte [di], 0xE5
    call sync_fat_to_disk
.del_done:
    pop di
    pop si
    pop cx
    pop es
    pop ds
    clc
    retf 2
.del_err:
    pop di
    pop si
    pop cx
    pop es
    pop ds
    stc
    retf 2

.open_all:
    push ds
    push es
    push cx
    push si
    push di
    mov si, dx
    mov di, si
.op_sl:
    lodsb
    test al, al
    jz .op_bs
    cmp al, '\'
    jne .op_sl
    mov di, si
    jmp .op_sl
.op_bs:
    mov si, di
    mov ax, 0x4000
    mov es, ax
    xor di, di
    mov cx, 64
.op_rl:
    cmp byte [es:di], 1
    jne .op_rn
    cmp byte [es:di + 1], 0x20
    jne .op_rn
    push si
    push di
    add di, 8
    call strcmp_nocase
    pop di
    pop si
    je .op_ram_hit
.op_rn:
    add di, 32
    loop .op_rl
    push ds
    xor ax, ax
    mov ds, ax
    mov al, [active_fs_type]
    pop ds
    cmp al, 1
    je .op_fat16
    xor ax, ax
    mov es, ax
    mov di, iso_name_buf
    xor cx, cx
.op_iu:
    lodsb
    test al, al
    jz .op_id
    cmp al, 'a'
    jb .op_is
    cmp al, 'z'
    ja .op_is
    sub al, 32
.op_is:
    stosb
    inc cx
    cmp cx, 24
    jb .op_iu
.op_id:
    mov byte [es:di], ';'
    mov byte [es:di + 1], '1'
    add cx, 2
    xor ax, ax
    mov ds, ax
    mov si, iso_name_buf
    call find_iso_file
    jc .op_err
    mov [disk_file_size], ecx
    mov word [disk_file_pos], 0
    cmp byte [active_fs_type], 2
    je .op_hyb
    mov [dap_lba], eax
    add ecx, 2047
    shr ecx, 11
    mov [dap_count], cx
    jmp .op_rd
.op_hyb:
    shl eax, 2
    add ecx, 511
    shr ecx, 9
    mov [dap_lba], eax
    mov [dap_count], cx
.op_rd:
    mov word [dap_off], 0x8000
    mov word [dap_seg], 0x5000
    call read_sectors_safe
    jc .op_err
    mov ax, 99
    jmp .op_ok
.op_fat16:
    call to_fat83
    xor ax, ax
    mov ds, ax
    mov si, fat_name_buf
    call find_fat_file
    jc .op_err
    mov [disk_file_size], ecx
    mov word [disk_file_pos], 0
    mov bx, 0x5000
    mov di, 0x8000
    call load_fat_chain
    mov ax, 99
    jmp .op_ok
.op_ram_hit:
    xor ax, ax
    mov ds, ax
    mov word [ram_read_pos], 0
    mov ax, di
    shr ax, 5
    add ax, 10
.op_ok:
    pop di
    pop si
    pop cx
    pop es
    pop ds
    clc
    retf 2
.op_err:
    pop di
    pop si
    pop cx
    pop es
    pop ds
    stc
    retf 2

.read_all:
    push es
    push si
    push di
    cmp bx, 99
    jne .rd_ram
    push ds
    xor ax, ax
    mov ds, ax
    mov eax, [disk_file_size]
    sub eax, [disk_file_pos]
    cmp eax, ecx
    jbe .rd_l1
    mov eax, ecx
.rd_l1:
    mov si, [disk_file_pos]
    add si, 0x8000
    add [disk_file_pos], si
    pop es
    mov di, dx
    mov cx, ax
    push ds
    mov bx, 0x5000
    mov ds, bx
    rep movsb
    pop ds
    pop di
    pop si
    pop es
    clc
    retf 2
.rd_ram:
    sub bx, 10
    shl bx, 5
    mov ax, 0x4000
    mov es, ax
    mov ax, [es:bx + 2]
    push ds
    xor si, si
    mov ds, si
    sub ax, [ram_read_pos]
    cmp ax, cx
    jbe .rd_l2
    mov ax, cx
.rd_l2:
    mov si, [es:bx + 6]
    add si, [ram_read_pos]
    add [ram_read_pos], ax
    pop es
    mov di, dx
    mov cx, ax
    push ds
    mov bx, 0x5000
    mov ds, bx
    rep movsb
    pop ds
    pop di
    pop si
    pop es
    clc
    retf 2

.write_all:
    push es
    push si
    push di
    cmp bx, 200
    jae .wr_fat16
    cmp bx, 10
    jb .wr_err
    sub bx, 10
    shl bx, 5
    mov ax, 0x4000
    mov es, ax
    mov di, [es:bx + 6]
    add di, [es:bx + 2]
    add [es:bx + 2], cx
    mov ax, 0x5000
    mov es, ax
    mov si, dx
    mov ax, cx
    rep movsb
    pop di
    pop si
    pop es
    clc
    retf 2
.wr_fat16:
    sub bx, 200
    shl bx, 5
    add bx, 0x9C00
    push ds
    xor ax, ax
    mov ds, ax
    call alloc_fat_cluster
    jc .wr_fat_fail
    mov [bx + 26], ax
    movzx ecx, cx
    mov [bx + 28], ecx
    sub ax, 2
    movzx dx, byte [fat_spc]
    mul dx
    add ax, [data_lba]
    movzx eax, ax
    mov [dap_lba], eax
    movzx dx, byte [fat_spc]
    mov [dap_count], dx
    pop ax
    mov [dap_seg], ax
    mov bx, sp
    mov ax, [ss:bx + 12]
    mov [dap_off], ax
    call write_sectors_safe
    call sync_fat_to_disk
    mov ax, cx
    pop di
    pop si
    pop es
    clc
    retf 2
.wr_fat_fail:
    pop ds
.wr_err:
    pop di
    pop si
    pop es
    stc
    retf 2

.close_all:
    clc
    retf 2

; ==========================================
; CHDIR
; ==========================================
.chdir_all:
    push ds
    push es
    pusha
    mov si, dx
    xor ax, ax
    mov es, ax
    cmp byte [si], '\'
    je .to_root
    cmp word [si], '..'
    je .to_root
    mov di, iso_name_buf
    xor cx, cx
.cd_up:
    lodsb
    test al, al
    jz .cd_up_done
    cmp al, 'a'
    jb .cd_st
    cmp al, 'z'
    ja .cd_st
    sub al, 32
.cd_st:
    stosb
    inc cx
    cmp cx, 20
    jb .cd_up
.cd_up_done:
    mov byte [es:di], 0
    xor ax, ax
    mov ds, ax
    mov [cd_name_len], cx
    mov ax, 0x4000
    mov es, ax
    xor di, di
    mov cx, 64
.cd_ram_loop:
    cmp byte [es:di], 1
    jne .cd_ram_next
    cmp byte [es:di + 1], 0x10
    jne .cd_ram_next
    push si
    push di
    mov si, iso_name_buf
    add di, 8
    call strcmp_nocase
    pop di
    pop si
    je .cd_ram_found
.cd_ram_next:
    add di, 32
    loop .cd_ram_loop
    xor ax, ax
    mov ds, ax
    mov es, ax
    cmp byte [active_fs_type], 1
    je .cd_fat16
    mov bx, 0x9C00
.cd_iso_loop:
    movzx dx, byte [bx]
    test dx, dx
    jz .cd_fail
    mov si, iso_name_buf
    lea di, [bx + 33]
    mov cx, [cd_name_len]
    repe cmpsb
    je .cd_iso_found
.cd_iso_next:
    add bx, dx
    cmp bx, 0xA400
    jb .cd_iso_loop
    jmp .cd_fail
.cd_iso_found:
    mov eax, [bx + 2]
    cmp byte [active_fs_type], 2
    je .cd_iso_hyb
    mov [dap_lba], eax
    mov word [dap_count], 2
    jmp .cd_iso_rd
.cd_iso_hyb:
    shl eax, 2
    mov [dap_lba], eax
    mov word [dap_count], 8
.cd_iso_rd:
    mov word [dap_off], 0x9C00
    mov word [dap_seg], 0x0000
    call read_sectors_safe
    jc .cd_fail
    mov byte [in_ram_dir], 0
    jmp .save_cwd_name
.cd_fat16:
    mov si, iso_name_buf
    call to_fat83
    mov bx, 0x9C00
.cd_fat_loop:
    cmp byte [bx], 0
    je .cd_fail
    cmp byte [bx], 0xE5
    je .cd_fat_next
    test byte [bx + 11], 0x10
    jz .cd_fat_next
    mov si, fat_name_buf
    mov di, bx
    mov cx, 11
    repe cmpsb
    je .cd_fat_found
.cd_fat_next:
    add bx, 32
    cmp bx, 0xBC00
    jb .cd_fat_loop
    jmp .cd_fail
.cd_fat_found:
    mov ax, [bx + 26]
    push ax
    sub ax, 2
    movzx cx, byte [fat_spc]
    mul cx
    add ax, [data_lba]
    movzx eax, ax
    mov [cur_dir_lba], eax
    pop ax
    mov bx, 0x0000
    mov di, 0x9C00
    call load_fat_chain
    mov byte [in_ram_dir], 0
    jmp .save_cwd_name
.cd_ram_found:
    xor ax, ax
    mov es, ax
    mov byte [es:in_ram_dir], 1
.save_cwd_name:
    xor ax, ax
    mov ds, ax
    mov es, ax
    mov si, iso_name_buf
    mov di, virtual_cwd
.cp_cwd:
    lodsb
    stosb
    test al, al
    jnz .cp_cwd
    jmp .chdir_ok
.to_root:
    xor ax, ax
    mov ds, ax
    mov es, ax
    mov byte [virtual_cwd], 0
    mov byte [in_ram_dir], 0
    mov dword [cur_dir_lba], 0
    cmp byte [active_fs_type], 1
    je .reload_fat_root
    mov eax, [iso_root_lba]
    cmp byte [active_fs_type], 2
    je .reload_hyb_root
    mov [dap_lba], eax
    mov word [dap_count], 1
    jmp .reload_do
.reload_hyb_root:
    shl eax, 2
    mov [dap_lba], eax
    mov word [dap_count], 4
    jmp .reload_do
.reload_fat_root:
    movzx eax, word [root_lba]
    mov [dap_lba], eax
    mov word [dap_count], 16
.reload_do:
    mov word [dap_off], 0x9C00
    mov word [dap_seg], 0x0000
    call read_sectors_safe
.chdir_ok:
    popa
    pop es
    pop ds
    clc
    retf 2
.cd_fail:
    popa
    pop es
    pop ds
    stc
    retf 2

.getcwd_iso:
    push si
    push di
    push ds
    mov di, si
    xor ax, ax
    mov ds, ax
    mov si, virtual_cwd
.gw_loop:
    lodsb
    stosb
    test al, al
    jnz .gw_loop
    pop ds
    pop di
    pop si
    clc
    retf 2

.find_first:
    push ds
    xor ax, ax
    mov ds, ax
    mov word [dir_scan_ptr], 0x9C00
    mov word [ram_scan_idx], 0
    pop ds
.find_next:
    push ds
    push es
    pusha
    xor ax, ax
    mov ds, ax
    mov es, [dta_seg]
    mov di, [dta_off]
    cmp byte [in_ram_dir], 1
    je .scan_ram_entries
    cmp byte [active_fs_type], 1
    je .scan_fat_entry
.scan_iso_entry:
    mov bx, [dir_scan_ptr]
    cmp bx, 0xA400
    jae .scan_ram_entries
    movzx dx, byte [bx]
    test dx, dx
    jz .scan_ram_entries
    add [dir_scan_ptr], dx
    cmp byte [bx + 32], 1
    jne .iso_valid_entry
    cmp byte [bx + 33], 0x01
    jbe .scan_iso_entry
.iso_valid_entry:
    mov byte [es:di + 0x15], 0x20
    test byte [bx + 25], 0x02
    jz .iso_not_dir
    mov byte [es:di + 0x15], 0x10
.iso_not_dir:
    mov word [es:di + 0x16], (8 << 11) | (10 << 5)
    mov word [es:di + 0x18], ((2026 - 1980) << 9) | (12 << 5) | 2
    mov eax, [bx + 10]
    mov [es:di + 0x1A], eax
    movzx cx, byte [bx + 32]
    lea si, [bx + 33]
    lea di, [di + 0x1E]
.iso_cp_name:
    lodsb
    cmp al, ';'
    je .iso_name_end
    stosb
    loop .iso_cp_name
.iso_name_end:
    mov byte [es:di], 0
    jmp .find_success
.scan_fat_entry:
    mov bx, [dir_scan_ptr]
    cmp bx, 0xBC00
    jae .scan_ram_entries
    cmp byte [bx], 0
    je .scan_ram_entries
    add word [dir_scan_ptr], 32
    cmp byte [bx], 0xE5
    je .scan_fat_entry
    cmp byte [bx + 11], 0x0F
    je .scan_fat_entry
    cmp byte [bx], '.'
    je .scan_fat_entry
    mov al, [bx + 11]
    mov [es:di + 0x15], al
    mov ax, [bx + 22]
    mov [es:di + 0x16], ax
    mov ax, [bx + 24]
    mov [es:di + 0x18], ax
    mov eax, [bx + 28]
    mov [es:di + 0x1A], eax
    lea di, [di + 0x1E]
    mov si, bx
    mov cx, 8
.fat_n1:
    lodsb
    cmp al, ' '
    je .fat_n1_done
    stosb
    loop .fat_n1
.fat_n1_done:
    lea si, [bx + 8]
    cmp byte [si], ' '
    je .fat_n_end
    mov byte [es:di], '.'
    inc di
    mov cx, 3
.fat_n2:
    lodsb
    cmp al, ' '
    je .fat_n_end
    stosb
    loop .fat_n2
.fat_n_end:
    mov byte [es:di], 0
    jmp .find_success
.scan_ram_entries:
    cmp byte [virtual_cwd], 0
    jne .no_more_files
    mov bx, [ram_scan_idx]
    cmp bx, 64
    jae .no_more_files
    inc word [ram_scan_idx]
    shl bx, 5
    push ds
    mov ax, 0x4000
    mov ds, ax
    cmp byte [bx], 1
    jne .ram_skip
    mov al, [bx + 1]
    mov [es:di + 0x15], al
    mov word [es:di + 0x16], (8 << 11) | (10 << 5)
    mov word [es:di + 0x18], ((2026 - 1980) << 9) | (12 << 5) | 2
    mov eax, [bx + 2]
    mov [es:di + 0x1A], eax
    lea si, [bx + 8]
    lea di, [di + 0x1E]
.ram_cp:
    lodsb
    stosb
    test al, al
    jnz .ram_cp
    pop ds
    jmp .find_success
.ram_skip:
    pop ds
    jmp .scan_ram_entries
.find_success:
    popa
    pop es
    pop ds
    clc
    retf 2
.no_more_files:
    popa
    pop es
    pop ds
    stc
    retf 2

; ==========================================
; EXEC
; ==========================================
.exec_prog:
    push ds
    push es
    pusha
    push ds
    xor ax, ax
    mov ds, ax
    mov ax, 0x2000
    cmp byte [exec_depth], 0
    je .got_base_seg
    mov ax, 0x6000
.got_base_seg:
    mov [cur_prog_seg], ax
    add ax, 0x0010
    mov [cur_body_seg], ax
    pop ds
    push ds
    push es
    mov si, [es:bx + 2]
    mov ds, [es:bx + 4]
    xor ax, ax
    mov es, ax
    mov es, [es:cur_prog_seg]
    mov di, 0x0080
    mov cx, 128
    rep movsb
    pop es
    pop ds
    mov si, dx
    xor ax, ax
    mov es, ax
    cmp byte [es:active_fs_type], 1
    je .exec_from_vhd
    mov di, iso_name_buf
    xor cx, cx
.conv_iso:
    lodsb
    test al, al
    jz .conv_iso_done
    cmp al, 'a'
    jb .st_iso
    cmp al, 'z'
    ja .st_iso
    sub al, 32
.st_iso:
    stosb
    inc cx
    cmp cx, 24
    jb .conv_iso
.conv_iso_done:
    mov byte [es:di], ';'
    mov byte [es:di + 1], '1'
    add cx, 2
    xor ax, ax
    mov ds, ax
    mov si, iso_name_buf
    call find_iso_file
    jc .exec_fail
    cmp byte [active_fs_type], 2
    je .read_hybrid_iso_file
    mov [dap_lba], eax
    add ecx, 2047
    shr ecx, 11
    mov [dap_count], cx
    mov word [dap_off], 0x0000
    mov ax, [cur_body_seg]
    mov [dap_seg], ax
    call read_sectors_safe
    jc .exec_fail
    jmp .start_loaded_prog
.read_hybrid_iso_file:
    shl eax, 2
    add ecx, 511
    shr ecx, 9
    mov [dap_lba], eax
    mov [dap_count], cx
    mov word [dap_off], 0x0000
    mov ax, [cur_body_seg]
    mov [dap_seg], ax
    call read_sectors_safe
    jc .exec_fail
    jmp .start_loaded_prog
.exec_from_vhd:
    call to_fat83
    xor ax, ax
    mov ds, ax
    mov si, fat_name_buf
    call find_fat_file
    jc .exec_fail
    mov bx, [cur_body_seg]
    mov di, 0x0000
    call load_fat_chain
.start_loaded_prog:
    xor ax, ax
    mov ds, ax
    movzx bx, byte [exec_depth]
    shl bx, 1
    mov [saved_ss_arr + bx], ss
    mov [saved_sp_arr + bx], sp
    inc byte [exec_depth]
    mov es, [cur_prog_seg]
    xor di, di
    mov cx, 64
    xor ax, ax
    rep stosw
    mov word [es:0x0000], 0x20CD
    mov word [es:0x0002], 0x9FFF
    mov bx, [cur_prog_seg]
    mov ds, [cur_body_seg]
    cmp word [0x0000], 0x5A4D
    je .run_mz_exe
    ; COM: копируем ровно столько, сколько весит файл
    mov cx, [disk_file_size]
    test cx, cx
    jnz .com_size_ok
    mov cx, 0xFFFF              ; fallback, если размер неизвестен
.com_size_ok:
    cmp cx, 0xFF00
    jbe .com_size_limited
    mov cx, 0xFF00
.com_size_limited:
    xor si, si
    mov di, 0x0100
    rep movsb
    mov ds, bx
    mov es, bx
    mov ss, bx
    mov sp, 0xFFFE
    push bx
    push word 0x0100
    retf
.run_mz_exe:
    mov dx, [0x0008]
    push ds
    pop ax
    add dx, ax
    mov cx, [0x0006]
    test cx, cx
    jz .reloc_done
    mov si, [0x0018]
.reloc_loop:
    mov di, [si]
    mov ax, [si + 2]
    add ax, dx
    mov es, ax
    add [es:di], dx
    add si, 4
    loop .reloc_loop
.reloc_done:
    mov ax, [0x000E]
    add ax, dx
    mov bp, [0x0010]
    mov cx, [0x0016]
    add cx, dx
    mov di, [0x0014]
    push ds
    xor si, si
    mov ds, si
    mov [exe_entry_off], di
    mov [exe_entry_seg], cx
    pop ds
    mov ss, ax
    mov sp, bp
    mov ds, bx
    mov es, bx
    db 0x2E, 0xFF, 0x2E
    dw exe_entry_off
.kernel_returned:
    cli
    xor ax, ax
    mov ds, ax
    cmp byte [exec_depth], 0
    je .skip_pop_lvl
    dec byte [exec_depth]
.skip_pop_lvl:
    movzx bx, byte [exec_depth]
    shl bx, 1
    mov ss, [saved_ss_arr + bx]
    mov sp, [saved_sp_arr + bx]
    sti
    popa
    pop es
    pop ds
.ok_iret:
    clc
    retf 2
.exec_fail:
    xor ax, ax
    mov ds, ax
    popa
    pop es
    pop ds
    stc
    retf 2

.ret_code:
    xor ax, ax
    iret
.prog_exit:
    jmp .kernel_returned

strcmp_nocase:
    push ax
    push bx
.lp:
    mov al, [si]
    mov bl, [es:di]
    cmp al, 'A'
    jb .n1
    cmp al, 'Z'
    ja .n1
    add al, 32
.n1:
    cmp bl, 'A'
    jb .n2
    cmp bl, 'Z'
    ja .n2
    add bl, 32
.n2:
    cmp al, bl
    jne .neq
    test al, al
    jz .eq
    inc si
    inc di
    jmp .lp
.eq:
    pop bx
    pop ax
    xor ax, ax
    ret
.neq:
    pop bx
    pop ax
    or al, 1
    ret

; ==========================================
; Данные (сектор 1+)
; ==========================================
in_ram_dir      db 0
exec_depth      db 0
req_drive_idx   db 0            ; v4.0: запрошенная буква диска
probe_drv       db 0            ; v4.0: BIOS-номер проверяемого диска
saved_bios_drv  db 0            ; v4.0: откат при неудачной проверке
cur_prog_seg    dw 0x2000
cur_body_seg    dw 0x2010
saved_ss_arr    dw 0, 0, 0, 0
saved_sp_arr    dw 0, 0, 0, 0
exe_entry_off   dw 0
exe_entry_seg   dw 0
iso_root_lba    dd 0
c_part_lba      dd 0
d_part_lba      dd 0
cur_part_lba    dd 0
cur_dir_lba     dd 0
probe_part_lba  dd 0            ; v4.0: LBA найденного FAT16-раздела
dta_off         dw 0x0080
dta_seg         dw 0x1000
dir_scan_ptr    dw 0x9C00
cd_name_len     dw 0
os_ver_major    db 4
os_ver_minor    db 0
mouse_present   db 0
mouse_visible   db 0
mouse_cycle     db 0
mouse_pkt       db 0, 0, 0
mouse_x         dw 320
mouse_y         dw 100
mouse_btn       dw 0
old_cursor_off  dw 0xFFFF
old_cursor_attr db 0x07
ram_scan_idx    dw 0
ram_data_ptr    dw 0
ram_read_pos    dw 0
disk_file_size  dd 0
disk_file_pos   dd 0
fat_spc         db 4
fat_lba         dw 0
fat_sec_cnt     dw 0
root_lba        dw 0
data_lba        dw 0
chain_seg       dw 0
chain_off       dw 0
iso_name_buf    times 32 db 0
fat_name_buf    times 12 db 0
virtual_cwd     times 64 db 0
times 8190 - ($ - $$) db 0
dw 0xAA55