[BITS 16]
[ORG 0100h]
start:
xor ax,ax
mov ds,ax
mov es,ax
mov ax,0013h
int 10h
mov ax,0A000h
mov es,ax
xor di,di
mov al,1
mov cx,64000
rep stosb
mov di,320*50+60
mov al,15
mov bx,40
.l1: mov cx,200
rep stosb
add di,120
dec bx
jnz .l1
mov di,320*130+58
mov al,15
mov cx,204
rep stosb
mov di,320*142+58
mov cx,204
rep stosb
mov cx,100
xor bp,bp
.bar: push cx
mov dx,10
mov di,320*131+60
add di,bp
.sb: mov byte [es:di],10
mov byte [es:di+1],10
add di,320
dec dx
jnz .sb
add bp,2
mov cx,0000h
mov dx,4000h
mov ah,86h
int 15h
pop cx
loop .bar
xor ax,ax
mov ds,ax
mov es,ax
in al,92h
or al,2
out 92h,al
cli
lgdt [gdt_desc]
mov eax,cr0
or eax,1
mov cr0,eax
jmp dword 08h:pm_entry
[BITS 32]
pm_entry:
mov ax,10h
mov ds,ax
mov es,ax
mov fs,ax
mov gs,ax
mov ss,ax
mov esp,90000h
jmp dword 08h:10000h
align 8
gdt_start:
dq 0
dw 0FFFFh,0,9A00h,00CFh
dw 0FFFFh,0,9200h,00CFh
gdt_end:
gdt_desc dw gdt_end-gdt_start-1
dd gdt_start
