[BITS 16]
[ORG 0100h]
start:
mov ax,cs
mov ds,ax
mov es,ax
mov ax,0013h
int 10h
push es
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
pop es
mov cx,100
xor bp,bp
.bar: push cx
push es
mov ax,0A000h
mov es,ax
mov dx,10
mov di,320*131+60
add di,bp
.sb: mov byte [es:di],10
mov byte [es:di+1],10
add di,320
dec dx
jnz .sb
add bp,2
pop es
mov cx,0000h
mov dx,7530h
mov ah,86h
int 15h
pop cx
loop .bar
mov ax,0003h
int 10h
mov si,msg_ok
.pr: lodsb
or al,al
jz .halt
mov ah,0Eh
int 10h
jmp .pr
.halt: xor ah,ah
int 16h
int 19h
msg_ok db "Comapct XP Loaded via BOOT.COM! Press any key to reboot...",13,10,0
