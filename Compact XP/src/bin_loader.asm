[BITS 16]
[ORG 7C00h]
start:
cli
xor ax,ax
mov ds,ax
mov es,ax
mov ss,ax
mov sp,7C00h
mov ax,0013h
int 10h
mov ax,0A000h
mov es,ax
xor di,di
mov al,1
mov cx,64000
rep stosb
mov di,320*90+60
mov al,10
mov bx,12
.b: mov cx,200
rep stosb
add di,120
dec bx
jnz .b
in al,92h
or al,2
out 92h,al
lgdt [gdt_desc]
mov eax,cr0
or eax,1
mov cr0,eax
jmp dword 08h:pm32
[BITS 32]
pm32:
mov ax,10h
mov ds,ax
mov es,ax
mov fs,ax
mov gs,ax
mov ss,ax
mov esp,90000h
mov esi,krn_bin
mov edi,10000h
mov ecx,16384
rep movsd
jmp dword 08h:10000h
align 8
gdt_start:
dq 0
dw 0FFFFh,0,9A00h,00CFh
dw 0FFFFh,0,9200h,00CFh
gdt_end:
gdt_desc dw gdt_end-gdt_start-1
dd gdt_start
times 510-($-$$) db 0
dw 0AA55h
krn_bin: incbin "W:\System\kernel32.bin"
times 65536-($-$$) db 0
