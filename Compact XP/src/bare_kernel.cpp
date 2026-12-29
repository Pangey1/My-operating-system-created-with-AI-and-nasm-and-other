typedef unsigned char u8; typedef unsigned short u16; typedef unsigned int u32;
static inline u8 inb(u16 p){u8 r;asm volatile("inb %1,%0":"=a"(r):"Nd"(p));return r;}
static inline void outb(u16 p,u8 v){asm volatile("outb %0,%1"::"a"(v),"Nd"(p));}
static inline u16 inw(u16 p){u16 r;asm volatile("inw %1,%0":"=a"(r):"Nd"(p));return r;}
static inline void outw(u16 p,u16 v){asm volatile("outw %0,%1"::"a"(v),"Nd"(p));}
u8* bg=(u8*)0x20000; u8* vid=(u8*)0xA0000;
u8* canvas=(u8*)0x30000; u8* saved_art=(u8*)0x35000; u8* undo_buf=(u8*)0x40000;
int vol=80, undo_cnt=0, has_art=0, has_note=0, lang=0;
u32 hd_mb[4]={0,0,0,0}; int hd_type[4]={0,0,0,0};
char cmd_in[24]={0}; int cmd_len=0; char cmd_out[26]="TYPE HELP"; char cwd[24]="C:"; int cwd_len=2;
u8 note_txt[96]={0}; int note_len=0;

const u8 k_en[58]={0,0,'1','2','3','4','5','6','7','8','9','0','-','=',0,0,'Q','W','E','R','T','Y','U','I','O','P','[',']',0,0,'A','S','D','F','G','H','J','K','L',';','\'','`',0,92,'Z','X','C','V','B','N','M',',','.','/',0,'*',0,' '};
const u8 k_en_sh[58]={0,0,'!','@','#','$','%','^','&','*','(',')','_','+',0,0,'Q','W','E','R','T','Y','U','I','O','P','{','}',0,0,'A','S','D','F','G','H','J','K','L',':','"','~',0,'|','Z','X','C','V','B','N','M','<','>','?',0,'*',0,' '};
const u8 k_ru[58]={0,0,'1','2','3','4','5','6','7','8','9','0','-','=',0,0,0x89,0x96,0x93,0x8A,0x85,0x8D,0x83,0x98,0x99,0x87,0x95,0x9A,0,0,0x94,0x9B,0x82,0x80,0x8F,0x90,0x8E,0x8B,0x84,0x86,0x9D,0x85,0,92,0x9F,0x97,0x91,0x8C,0x88,0x92,0x9C,0x81,0x9E,'.',0,'*',0,' '};

const u8 fnt[48][8]={
 {0x18,0x3C,0x66,0x66,0x7E,0x66,0x66,0},{0x7C,0x66,0x66,0x7C,0x66,0x66,0x7C,0},{0x3C,0x66,0x60,0x60,0x60,0x66,0x3C,0},
 {0x78,0x6C,0x66,0x66,0x66,0x6C,0x78,0},{0x7E,0x60,0x60,0x78,0x60,0x60,0x7E,0},{0x7E,0x60,0x60,0x78,0x60,0x60,0x60,0},
 {0x3C,0x66,0x60,0x6E,0x66,0x66,0x3E,0},{0x66,0x66,0x66,0x7E,0x66,0x66,0x66,0},{0x3C,0x18,0x18,0x18,0x18,0x18,0x3C,0},
 {0x1E,0x0C,0x0C,0x0C,0x6C,0x6C,0x38,0},{0x66,0x6C,0x78,0x70,0x78,0x6C,0x66,0},{0x60,0x60,0x60,0x60,0x60,0x60,0x7E,0},
 {0x63,0x77,0x7F,0x6B,0x63,0x63,0x63,0},{0x66,0x76,0x7E,0x7E,0x6E,0x66,0x66,0},{0x3C,0x66,0x66,0x66,0x66,0x66,0x3C,0},
 {0x7C,0x66,0x66,0x7C,0x60,0x60,0x60,0},{0x3C,0x66,0x66,0x66,0x6A,0x6C,0x36,0},{0x7C,0x66,0x66,0x7C,0x6C,0x66,0x66,0},
 {0x3C,0x66,0x60,0x3C,0x06,0x66,0x3C,0},{0x7E,0x18,0x18,0x18,0x18,0x18,0x18,0},{0x66,0x66,0x66,0x66,0x66,0x66,0x3C,0},
 {0x66,0x66,0x66,0x66,0x66,0x3C,0x18,0},{0x63,0x63,0x63,0x6B,0x7F,0x77,0x63,0},{0x66,0x66,0x3C,0x18,0x3C,0x66,0x66,0},
 {0x66,0x66,0x66,0x3C,0x18,0x18,0x18,0},{0x7E,0x06,0x0C,0x18,0x30,0x60,0x7E,0},{0x3C,0x66,0x6E,0x76,0x66,0x66,0x3C,0},
 {0x18,0x38,0x18,0x18,0x18,0x18,0x7E,0},{0x3C,0x66,0x06,0x0C,0x30,0x60,0x7E,0},{0x3C,0x66,0x06,0x1C,0x06,0x66,0x3C,0},
 {0x0C,0x1C,0x3C,0x6C,0x7E,0x0C,0x0C,0},{0x7E,0x60,0x7C,0x06,0x06,0x66,0x3C,0},{0x3C,0x60,0x7C,0x66,0x66,0x66,0x3C,0},
 {0x7E,0x06,0x0C,0x18,0x30,0x30,0x30,0},{0x3C,0x66,0x66,0x3C,0x66,0x66,0x3C,0},{0x3C,0x66,0x66,0x3E,0x06,0x66,0x3C,0},
 {0x00,0x18,0x18,0x00,0x18,0x18,0x00,0},{0x40,0x20,0x10,0x08,0x04,0x02,0x01,0},{0x30,0x18,0x0C,0x06,0x0C,0x18,0x30,0},
 {0x0C,0x18,0x30,0x60,0x30,0x18,0x0C,0},{0x00,0x00,0x00,0x00,0x00,0x18,0x18,0},{0x00,0x00,0x00,0x7E,0x00,0x00,0x00,0},
 {0x18,0x18,0x18,0x18,0x18,0x00,0x18,0},{0x3C,0x66,0x06,0x0C,0x18,0x00,0x18,0},{0x00,0x00,0x18,0x7E,0x18,0x00,0x00,0},
 {0x66,0x66,0x00,0x00,0x00,0x00,0x00,0},{0x3C,0x66,0x6E,0x6E,0x60,0x62,0x3C,0},{0x66,0x00,0x00,0x00,0x00,0x00,0x00,0}
};
const u8 ru_fnt[32][8]={
 {0x18,0x3C,0x66,0x66,0x7E,0x66,0x66,0},{0x7E,0x60,0x60,0x7C,0x66,0x66,0x7C,0},{0x7C,0x66,0x66,0x7C,0x66,0x66,0x7C,0},
 {0x7E,0x60,0x60,0x60,0x60,0x60,0x60,0},{0x1E,0x36,0x36,0x36,0x36,0x7F,0x63,0},{0x7E,0x60,0x60,0x78,0x60,0x60,0x7E,0},
 {0x6B,0x6B,0x3E,0x1C,0x3E,0x6B,0x6B,0},{0x3C,0x66,0x06,0x1C,0x06,0x66,0x3C,0},{0x66,0x66,0x6E,0x7E,0x76,0x66,0x66,0},
 {0x3C,0x66,0x6E,0x7E,0x76,0x66,0x66,0},{0x66,0x6C,0x78,0x70,0x78,0x6C,0x66,0},{0x1E,0x36,0x36,0x36,0x36,0x36,0x66,0},
 {0x63,0x77,0x7F,0x6B,0x63,0x63,0x63,0},{0x66,0x66,0x66,0x7E,0x66,0x66,0x66,0},{0x3C,0x66,0x66,0x66,0x66,0x66,0x3C,0},
 {0x7E,0x66,0x66,0x66,0x66,0x66,0x66,0},{0x7C,0x66,0x66,0x7C,0x60,0x60,0x60,0},{0x3C,0x66,0x60,0x60,0x60,0x66,0x3C,0},
 {0x7E,0x18,0x18,0x18,0x18,0x18,0x18,0},{0x66,0x66,0x66,0x3E,0x06,0x66,0x3C,0},{0x18,0x7E,0x5A,0x5A,0x7E,0x18,0x18,0},
 {0x66,0x66,0x3C,0x18,0x3C,0x66,0x66,0},{0x66,0x66,0x66,0x66,0x66,0x7F,0x03,0},{0x66,0x66,0x66,0x3E,0x06,0x06,0x06,0},
 {0x6B,0x6B,0x6B,0x6B,0x6B,0x7F,0x00,0},{0x6B,0x6B,0x6B,0x6B,0x6B,0x7F,0x03,0},{0x78,0x18,0x18,0x1E,0x1B,0x1B,0x1E,0},
 {0x63,0x63,0x63,0x7B,0x6B,0x6B,0x7B,0},{0x60,0x60,0x60,0x7C,0x66,0x66,0x7C,0},{0x3C,0x66,0x06,0x1E,0x06,0x66,0x3C,0},
 {0x6E,0x7B,0x7B,0x7B,0x7B,0x7B,0x6E,0},{0x3E,0x66,0x66,0x3E,0x1E,0x36,0x66,0}
};
void wait_ticks(u32 t){for(u32 i=0;i<t;i++){while(!(inb(0x61)&0x10));while(inb(0x61)&0x10);}}
void beep(u32 f,u32 ms){if(vol<=0)return;u32 d=1193180/f;outb(0x43,0xB6);outb(0x42,(u8)d);outb(0x42,(u8)(d>>8));u8 t=inb(0x61);outb(0x61,t|3);wait_ticks((ms*(u32)vol)/3);outb(0x61,t&0xFC);}
void shutdown_pc(){outw(0xB004,0x2000);outw(0x0604,0x2000);outw(0x4004,0x3400);while(1)asm volatile("hlt");}
int streq(const char* a,const char* b){while(*a&&*b){if(*a!=*b)return 0;a++;b++;}return *a==*b;}
int strsw(const char* a,const char* p){while(*p){if(*a++!=*p++)return 0;}return 1;}
void scpy(char* d,const char* s){while(*s)*d++=*s++;*d=0;}
void px(int x,int y,u8 c){if(x>=0&&x<320&&y>=0&&y<200)bg[y*320+x]=c;}
void rect(int x,int y,int w,int h,u8 c){for(int j=y;j<y+h;j++)for(int i=x;i<x+w;i++)px(i,j,c);}
void box3d(int x,int y,int w,int h,u8 c){rect(x,y,w,h,c);rect(x,y,w,1,15);rect(x,y,1,h,15);rect(x,y+h-1,w,1,8);rect(x+w-1,y,1,h,8);}
void draw_ch(int x,int y,u8 ch,u8 c){
    if(ch>=0x80&&ch<=0x9F){for(int r=0;r<8;r++)for(int b=0;b<8;b++)if(ru_fnt[ch-0x80][r]&(1<<(7-b)))px(x+b,y+r,c);return;}
    int idx=-1;
    if(ch>=97&&ch<=122)ch-=32;
    if(ch>=65&&ch<=90)idx=ch-65; else if(ch>=48&&ch<=57)idx=26+(ch-48);
    else if(ch==':')idx=36; else if(ch==92)idx=37; else if(ch=='>')idx=38; else if(ch=='<')idx=39;
    else if(ch=='.')idx=40; else if(ch=='-')idx=41; else if(ch=='!')idx=42; else if(ch=='?')idx=43;
    else if(ch=='+')idx=44; else if(ch=='_')idx=45; else if(ch=='@')idx=46; else if(ch=='"')idx=47;
    if(idx>=0)for(int r=0;r<8;r++)for(int b=0;b<8;b++)if(fnt[idx][r]&(1<<(7-b)))px(x+b,y+r,c);
}
void txt(int x,int y,const char* s,u8 c){while(*s){draw_ch(x,y,(u8)*s++,c);x+=8;}}
void num(int x,int y,u32 v,u8 c){char b[12];int p=0;if(v==0){b[p++]='0';}else{char t[12];int k=0;while(v>0){t[k++]=(char)('0'+(v%10));v/=10;}while(k>0)b[p++]=t[--k];}b[p]=0;txt(x,y,b,c);}
u8 rtc(u8 r){outb(0x70,r);u8 v=inb(0x71);return (v&15)+((v>>4)*10);}

void scan_disks(){
    u16 ports[2]={0x1F0,0x170};
    for(int c=0;c<2;c++){
        u16 base=ports[c];
        for(int d=0;d<2;d++){
            int idx=c*2+d; hd_type[idx]=0; hd_mb[idx]=0;
            outb(base+6, 0xA0|(d<<4));
            for(volatile int w=0;w<1000;w++);
            outb(base+2,0); outb(base+3,0); outb(base+4,0); outb(base+5,0);
            outb(base+7,0xEC);
            u8 st=inb(base+7);
            if(st==0)continue;
            int tout=50000; while((inb(base+7)&0x80)&&tout--);
            u8 cl=inb(base+4), ch=inb(base+5);
            if(cl==0x14&&ch==0xEB){hd_type[idx]=2;hd_mb[idx]=700;continue;}
            if(inb(base+7)&1)continue;
            tout=50000; while(!(inb(base+7)&8)&&tout--);
            if(tout<=0)continue;
            u16 id[256]; for(int i=0;i<256;i++)id[i]=inw(base);
            u32 sec=((u32)id[61]<<16)|id[60];
            if(sec>0){hd_type[idx]=1;hd_mb[idx]=sec/2048;}
        }
    }
}

void mw(){for(int i=0;i<50000;i++)if(!(inb(0x64)&2))return;}
void mr(){for(int i=0;i<50000;i++)if(inb(0x64)&1)return;}
void mcmd(u8 c){mw();outb(0x64,0xD4);mw();outb(0x60,c);mr();inb(0x60);}
void minit(){mw();outb(0x64,0xA8);mw();outb(0x64,0x20);mr();u8 s=inb(0x60)|2;mw();outb(0x64,0x60);mw();outb(0x60,s);mcmd(0xF6);mcmd(0xF4);}
void draw_cur(int x,int y){for(int j=0;j<10;j++)for(int i=0;i<=j&&i<7;i++){int cx=x+i,cy=y+j;if(cx>=0&&cx<320&&cy>=0&&cy<200)vid[cy*320+cx]=(i==0||j==9||i==j)?0:15;}}
void restore_cur(int x,int y){for(int j=0;j<10;j++)for(int i=0;i<7;i++){int cx=x+i,cy=y+j;if(cx>=0&&cx<320&&cy>=0&&cy<200)vid[cy*320+cx]=bg[cy*320+cx];}}
void flip_all(int mx,int my){u32* s=(u32*)bg;u32* d=(u32*)vid;for(int i=0;i<16000;i++)d[i]=s[i];draw_cur(mx,my);}
void save_undo(){if(undo_cnt<8){u8* dst=undo_buf+(undo_cnt*160*80);for(int i=0;i<160*80;i++)dst[i]=canvas[i];undo_cnt++;}}
void do_undo(){if(undo_cnt>0){undo_cnt--;u8* src=undo_buf+(undo_cnt*160*80);for(int i=0;i<160*80;i++)canvas[i]=src[i];}}
void paint_dot(int cx,int cy,u8 col,int sz){for(int dy=-sz;dy<=sz;dy++)for(int dx=-sz;dx<=sz;dx++){int px_x=cx+dx,px_y=cy+dy;if(px_x>=0&&px_x<160&&px_y>=0&&px_y<80)canvas[px_y*160+px_x]=col;}}

void exec_cmd(int* win){
    if(streq(cmd_in,"HELP")) scpy(cmd_out,"DIR VER TIME CLS BEEP");
    else if(streq(cmd_in,"VER")) scpy(cmd_out,"COMAPCT XP 32-BIT V1.0");
    else if(streq(cmd_in,"DIR")) scpy(cmd_out,"SYSTEM USER BOOT");
    else if(streq(cmd_in,"CLS")) scpy(cmd_out,"");
    else if(streq(cmd_in,"SYSINFO")) scpy(cmd_out,"CPU X86 32B VGA 320X200");
    else if(streq(cmd_in,"DATE")) scpy(cmd_out,"29.12.2026 COMAPCT XP");
    else if(streq(cmd_in,"TIME")){u8 hh=rtc(4),mm=rtc(2);cmd_out[0]='0'+hh/10;cmd_out[1]='0'+hh%10;cmd_out[2]=':';cmd_out[3]='0'+mm/10;cmd_out[4]='0'+mm%10;cmd_out[5]=0;}
    else if(streq(cmd_in,"BEEP")){beep(1000,80);scpy(cmd_out,"BEEP OK");}
    else if(strsw(cmd_in,"ECHO ")) scpy(cmd_out,cmd_in+5);
    else if(streq(cmd_in,"PAINT")){*win=3;scpy(cmd_out,"STARTED MSPAINT.EXE");}
    else if(streq(cmd_in,"MYPC")){*win=2;scpy(cmd_out,"STARTED MYPC.EXE");}
    else if(streq(cmd_in,"NOTEPAD")){*win=5;scpy(cmd_out,"STARTED NOTEPLUS.EXE");}
    else if(streq(cmd_in,"REBOOT")) outb(0x64,0xFE);
else if(streq(cmd_in,"SHUTDOWN")) shutdown_pc();
else scpy(cmd_out,"BAD COMMAND OR FILE");
cmd_len=0; cmd_in[0]=0;
}
void render(int menu,int win,int wx,int wy,int sel,int sbox,int sx1,int sy1,int sx2,int sy2,u8 pcol,int psz,int vpop,int pc_dir,int pc_del,int pc_fs){
rect(0,0,320,115,9); rect(40,22,40,10,15); rect(48,17,24,16,15); rect(195,30,48,12,15); rect(205,23,26,18,15);
rect(0,115,320,67,2); for(int x=0;x<320;x++){int h=18-(x-115)*(x-115)/1100;if(h>0)rect(x,115-h,1,h,2);}
if(sel&1)rect(6,8,42,36,1);  box3d(14,10,20,20,11); txt(9,33,"MYPC",15);
if(sel&2)rect(6,46,42,36,1); box3d(14,48,20,20,15); txt(6,71,"PAINT",15);
if(sel&4)rect(6,84,40,36,1); box3d(14,86,20,20,7);  txt(12,109,"CMD",15);
if(sel&8)rect(4,122,48,36,1);box3d(14,124,20,20,14);txt(2,147,"NOTEPAD",15);
if(has_art){box3d(58,10,20,20,13);txt(48,33,"ART.BMP",15);}
if(sbox){int x1=sx1<sx2?sx1:sx2,x2=sx1>sx2?sx1:sx2,y1=sy1<sy2?sy1:sy2,y2=sy1>sy2?sy1:sy2;for(int x=x1;x<=x2;x+=2){px(x,y1,15);px(x,y2,15);}for(int y=y1;y<=y2;y+=2){px(x1,y,15);px(x2,y,15);}}
if(win>0){
int ww=(win==3)?214:210, wh=(win==3)?138:118;
box3d(wx,wy,ww,wh,7); rect(wx+2,wy+2,ww-4,13,1);
box3d(wx+ww-16,wy+3,12,11,12); txt(wx+ww-14,wy+5,"X",15);
if(win==2){
txt(wx+6,wy+5,"MYPC - REAL DRIVES",15);
box3d(wx+6,wy+18,44,12,7); txt(wx+9,wy+20,"<BACK",0);
box3d(wx+54,wy+18,44,12,14); txt(wx+57,wy+20,"SCAN",0);
box3d(wx+102,wy+18,44,12,11); txt(wx+105,wy+20,pc_fs?"FAT32":"NTFS",0);
box3d(wx+150,wy+18,44,12,12); txt(wx+154,wy+20,pc_del?"UNDO":"DEL",15);
rect(wx+6,wy+34,197,76,15);
if(pc_dir==0){
int ry=wy+38;
for(int i=0;i<4;i++){
if(hd_type[i]==1){
char dlbl[6]={(char)('C'+i),':',92,0};
txt(wx+8,ry,dlbl,1);
u32 tot=hd_mb[i]; u32 used=(tot>120)?120:(tot/2); u32 fr=(tot>used)?(tot-used):0;
txt(wx+36,ry,"U:",8); num(wx+52,ry,used,12);
txt(wx+92,ry,"F:",8); num(wx+108,ry,fr,2);
txt(wx+152,ry,"MB",0);
ry+=14;
} else if(hd_type[i]==2){
txt(wx+8,ry,"CDROM: CONPACT ISO",4); ry+=14;
}
}
if(ry==wy+38) txt(wx+10,ry,"NO ATA DRIVES FOUND",12);
} else if(pc_dir==1){
txt(wx+10,wy+38,"DIR: SYSTEM",8);
if(!pc_del) txt(wx+10,wy+52,"KERNEL.EXE  OK",0); else txt(wx+10,wy+52,"[DELETED - UNDO]",12);
txt(wx+10,wy+66,"SHELL.EXE   OK",0);
txt(wx+10,wy+80,"MYPC.EXE    OK",0);
}
} else if(win==3){
txt(wx+6,wy+5,"MSPAINT XP",15);
for(int j=0;j<80;j++)for(int i=0;i<160;i++)px(wx+8+i,wy+18+j,canvas[j*160+i]);
box3d(wx+172,wy+18,36,13,(psz==0)?14:7); txt(wx+178,wy+20,"1PX",0);
box3d(wx+172,wy+33,36,13,(psz==1)?14:7); txt(wx+178,wy+35,"3PX",0);
box3d(wx+172,wy+48,36,13,(psz==2)?14:7); txt(wx+178,wy+50,"5PX",0);
box3d(wx+172,wy+64,36,13,7); txt(wx+174,wy+66,"UNDO",0);
box3d(wx+172,wy+79,36,13,12); txt(wx+178,wy+81,"CLR",15);
box3d(wx+172,wy+94,36,13,10); txt(wx+174,wy+96,"SAVE",0);
for(int c=0;c<16;c++){int cx=wx+8+(c*12);box3d(cx,wy+111,11,13,(u8)c);if(pcol==(u8)c)rect(cx+3,wy+126,5,3,0);}
} else if(win==4){
txt(wx+6,wy+5,"CMD.EXE",15); rect(wx+6,wy+18,198,92,0);
txt(wx+10,wy+23,"COMAPCT XP TERMINAL",7);
txt(wx+10,wy+38,cmd_out,10);
char pr[4]={'C',':',92,'>'}; pr[3]='>';
draw_ch(wx+10,wy+56,'C',15); draw_ch(wx+18,wy+56,':',15); draw_ch(wx+26,wy+56,92,15); draw_ch(wx+34,wy+56,'>',15);
txt(wx+42,wy+56,cmd_in,14);
rect(wx+42+(cmd_len*8),wy+63,7,2,15);
} else if(win==5){
txt(wx+6,wy+5,"NOTE+PAD - NOTE.TXT",15);
box3d(wx+6,wy+18,52,12,10); txt(wx+10,wy+20,"SAVE",0);
box3d(wx+62,wy+18,52,12,12); txt(wx+68,wy+20,"CLEAR",15);
rect(wx+6,wy+33,198,77,15);
for(int i=0;i<note_len;i++) draw_ch(wx+10+(i%23)*8, wy+38+(i/23)*11, note_txt[i], 0);
} else if(win==6){
txt(wx+6,wy+5,"VIEWER - ART.BMP",15);
for(int j=0;j<80;j++)for(int i=0;i<160;i++)px(wx+24+i,wy+24+j,saved_art[j*160+i]);
}
}
box3d(0,182,320,18,7); box3d(2,184,50,14,2); txt(7,187,"START",15);
box3d(204,184,24,14,1); txt(208,187,lang?"RU":"EN",15);
box3d(232,184,38,14,7); txt(236,187,"VOL",0);
u8 hh=rtc(4),mm=rtc(2); char tb[6]={(char)('0'+hh/10),(char)('0'+hh%10),':',(char)('0'+mm/10),(char)('0'+mm%10),0};
txt(275,187,tb,0);
if(vpop){box3d(195,134,116,46,7);txt(202,140,"VOL:",0);num(238,140,vol,1);rect(202,156,100,6,8);rect(202,156,vol,6,10);box3d(199+vol,152,6,14,15);}
if(menu){
box3d(2,58,104,124,7); rect(4,60,100,13,1); txt(8,63,"COMAPCT XP",15);
txt(10,79,"MYPC",0); txt(10,95,"PAINT",0); txt(10,111,"CMD",0); txt(10,127,"NOTEPAD",0);
box3d(6,144,96,15,14); txt(26,148,"REBOOT",0);
box3d(6,162,96,15,12); txt(18,166,"SHUTDOWN",15);
}
}
extern "C" void kmain(){
for(int i=0;i<16080;i++)canvas[i]=15;
scan_disks();
int menu=0,win=2,wx=52,wy=20,mx=160,my=100,st=0,pbtn=0,drag=0,dx=0,dy=0,alt=0,ctrl=0,shift=0,e0=0;
int sel=0,sbox=0,sx1=0,sy1=0,vpop=0,vdrag=0,psz=1,drawing=0,last_ico=0,pc_dir=0,pc_del=0,pc_fs=1; u32 clk_age=999; u8 pcol=4,pkt[3];
render(menu,win,wx,wy,sel,0,0,0,0,0,pcol,psz,vpop,pc_dir,pc_del,pc_fs); flip_all(mx,my);
minit(); beep(523,50); beep(659,50); beep(784,80);
while(1){
if(clk_age<999)clk_age++;
u8 sr=inb(0x64);
if(sr&1){
u8 d=inb(0x60);
if(sr&0x20){
if(st==0&&!(d&8))continue;
pkt[st++]=d;
if(st==3){
st=0; int omx=mx,omy=my,redraw=0;
mx+=(int)(signed char)pkt[1]*2; my-=(int)(signed char)pkt[2]*2;
if(mx<0)mx=0; if(mx>312)mx=312; if(my<0)my=0; if(my>190)my=190;
int btn=pkt[0]&1; int ww=(win==3)?214:210;
if(btn&&!pbtn){
if(mx>=2&&mx<=52&&my>=184){menu=!menu;vpop=0;redraw=1;beep(880,25);}
else if(mx>=204&&mx<=228&&my>=184){lang=!lang;redraw=1;beep(950,20);}
else if(mx>=232&&mx<=270&&my>=184){vpop=!vpop;menu=0;redraw=1;beep(700,25);}
else if(vpop&&mx>=198&&mx<=306&&my>=150&&my<=168){vdrag=1;vol=mx-202;if(vol<0)vol=0;if(vol>100)vol=100;redraw=1;}
else if(win&&mx>=wx+ww-16&&mx<=wx+ww-4&&my>=wy+3&&my<=wy+14){win=0;redraw=1;beep(440,25);}
else if(win&&mx>=wx&&mx<=wx+ww-17&&my>=wy&&my<=wy+15){drag=1;dx=mx-wx;dy=my-wy;}
else if(win==2&&mx>=wx+6&&mx<=wx+50&&my>=wy+18&&my<=wy+30){pc_dir=0;redraw=1;}
else if(win==2&&mx>=wx+54&&mx<=wx+98&&my>=wy+18&&my<=wy+30){scan_disks();pc_dir=0;redraw=1;beep(600,30);}
else if(win==2&&mx>=wx+102&&mx<=wx+146&&my>=wy+18&&my<=wy+30){pc_fs=!pc_fs;redraw=1;beep(750,25);}
else if(win==2&&mx>=wx+150&&mx<=wx+194&&my>=wy+18&&my<=wy+30){if(pc_dir==1)pc_del=!pc_del;redraw=1;beep(500,25);}
else if(win==2&&pc_dir==0&&mx>=wx+8&&mx<=wx+180&&my>=wy+36&&my<=wy+50){pc_dir=1;redraw=1;}
else if(win==3&&mx>=wx+8&&mx<wx+168&&my>=wy+18&&my<wy+98){save_undo();drawing=1;paint_dot(mx-(wx+8),my-(wy+18),pcol,psz);redraw=1;}
else if(win==3&&mx>=wx+172&&mx<=wx+208&&my>=wy+18&&my<=wy+31){psz=0;redraw=1;}
else if(win==3&&mx>=wx+172&&mx<=wx+208&&my>=wy+33&&my<=wy+46){psz=1;redraw=1;}
else if(win==3&&mx>=wx+172&&mx<=wx+208&&my>=wy+48&&my<=wy+61){psz=2;redraw=1;}
else if(win==3&&mx>=wx+172&&mx<=wx+208&&my>=wy+64&&my<=wy+77){do_undo();redraw=1;beep(500,15);}
else if(win==3&&mx>=wx+172&&mx<=wx+208&&my>=wy+79&&my<=wy+92){save_undo();for(int i=0;i<16080;i++)canvas[i]=15;redraw=1;}
else if(win==3&&mx>=wx+172&&mx<=wx+208&&my>=wy+94&&my<=wy+107){for(int i=0;i<16080;i++)saved_art[i]=canvas[i];has_art=1;redraw=1;beep(950,40);}
else if(win==3&&mx>=wx+8&&mx<wx+200&&my>=wy+111&&my<=wy+124){pcol=(u8)((mx-(wx+8))/12);redraw=1;}
else if(win==5&&mx>=wx+6&&mx<=wx+58&&my>=wy+18&&my<=wy+30){has_note=1;redraw=1;beep(950,40);}
else if(win==5&&mx>=wx+62&&mx<=wx+114&&my>=wy+18&&my<=wy+30){note_len=0;note_txt[0]=0;redraw=1;}
else if(menu&&mx>=6&&mx<=102&&my>=144&&my<=159)outb(0x64,0xFE);
else if(menu&&mx>=6&&mx<=102&&my>=162&&my<=177)shutdown_pc();
else if(menu&&mx>=6&&mx<=102&&my>=76&&my<=89){win=2;menu=0;redraw=1;}
else if(menu&&mx>=6&&mx<=102&&my>=92&&my<=105){win=3;menu=0;redraw=1;}
else if(menu&&mx>=6&&mx<=102&&my>=108&&my<=121){win=4;menu=0;redraw=1;}
else if(menu&&mx>=6&&mx<=102&&my>=124&&my<=137){win=5;menu=0;redraw=1;}
else if(mx>=10&&mx<=40&&my>=10&&my<=40){if(last_ico==1&&clk_age<60){win=2;sel=0;last_ico=0;beep(900,25);}else{sel=1;last_ico=1;clk_age=0;beep(700,15);}menu=0;vpop=0;redraw=1;}
else if(mx>=10&&mx<=42&&my>=48&&my<=78){if(last_ico==2&&clk_age<60){win=3;sel=0;last_ico=0;beep(900,25);}else{sel=2;last_ico=2;clk_age=0;beep(700,15);}menu=0;vpop=0;redraw=1;}
else if(mx>=10&&mx<=40&&my>=86&&my<=116){if(last_ico==4&&clk_age<60){win=4;sel=0;last_ico=0;beep(900,25);}else{sel=4;last_ico=4;clk_age=0;beep(700,15);}menu=0;vpop=0;redraw=1;}
else if(mx>=10&&mx<=48&&my>=124&&my<=154){if(last_ico==8&&clk_age<60){win=5;sel=0;last_ico=0;beep(900,25);}else{sel=8;last_ico=8;clk_age=0;beep(700,15);}menu=0;vpop=0;redraw=1;}
else if(has_art&&mx>=52&&mx<=88&&my>=10&&my<=40){win=6;menu=0;redraw=1;beep(900,25);}
else if(my<182){sel=0;last_ico=0;menu=0;vpop=0;sbox=1;sx1=mx;sy1=my;redraw=1;}
}
if(btn&&vdrag){vol=mx-202;if(vol<0)vol=0;if(vol>100)vol=100;redraw=1;}
if(btn&&drawing&&win==3){if(mx>=wx+8&&mx<wx+168&&my>=wy+18&&my<wy+98){paint_dot(mx-(wx+8),my-(wy+18),pcol,psz);redraw=1;}}
if(btn&&sbox){int x1=sx1<mx?sx1:mx,x2=sx1>mx?sx1:mx,y1=sy1<my?sy1:my,y2=sy1>my?sy1:my;sel=0;if(x1<=35&&x2>=14&&y1<=30&&y2>=10)sel|=1;if(x1<=35&&x2>=14&&y1<=68&&y2>=48)sel|=2;if(x1<=35&&x2>=14&&y1<=106&&y2>=86)sel|=4;if(x1<=35&&x2>=14&&y1<=144&&y2>=124)sel|=8;redraw=1;}
if(!btn){drag=0;drawing=0;if(vdrag){vdrag=0;beep(880,35);}if(sbox){sbox=0;redraw=1;}}
if(drag){wx=mx-dx;wy=my-dy;if(wx<0)wx=0;if(wx>105)wx=105;if(wy<0)wy=0;if(wy>42)wy=42;redraw=1;}
pbtn=btn;
if(redraw){render(menu,win,wx,wy,sel,sbox,sx1,sy1,mx,my,pcol,psz,vpop,pc_dir,pc_del,pc_fs);flip_all(mx,my);}
else if(omx!=mx||omy!=my){restore_cur(omx,omy);draw_cur(mx,my);}
}
} else {
if(d==0xE0){e0=1;continue;}
if(e0){e0=0;if(d==0x5B||d==0x5C){menu=!menu;vpop=0;render(menu,win,wx,wy,sel,0,0,0,0,0,pcol,psz,vpop,pc_dir,pc_del,pc_fs);flip_all(mx,my);beep(880,25);}continue;}
if(d==0x2A||d==0x36){shift=1;if(alt||ctrl){lang=!lang;render(menu,win,wx,wy,sel,0,0,0,0,0,pcol,psz,vpop,pc_dir,pc_del,pc_fs);flip_all(mx,my);beep(950,20);}continue;}
if(d==0xAA||d==0xB6){shift=0;continue;}
if(d==0x38){alt=1;if(shift){lang=!lang;render(menu,win,wx,wy,sel,0,0,0,0,0,pcol,psz,vpop,pc_dir,pc_del,pc_fs);flip_all(mx,my);beep(950,20);}continue;}
if(d==0xB8){alt=0;continue;}
if(d==0x1D){ctrl=1;if(shift){lang=!lang;render(menu,win,wx,wy,sel,0,0,0,0,0,pcol,psz,vpop,pc_dir,pc_del,pc_fs);flip_all(mx,my);beep(950,20);}continue;}
if(d==0x9D){ctrl=0;continue;}
if(d<58){
if(ctrl&&d==0x01){menu=!menu;vpop=0;render(menu,win,wx,wy,sel,0,0,0,0,0,pcol,psz,vpop,pc_dir,pc_del,pc_fs);flip_all(mx,my);}
else if(ctrl&&d==0x2C&&win==3){do_undo();render(menu,win,wx,wy,sel,0,0,0,0,0,pcol,psz,vpop,pc_dir,pc_del,pc_fs);flip_all(mx,my);}
else if(alt&&d==0x3E){win=0;render(menu,win,wx,wy,sel,0,0,0,0,0,pcol,psz,vpop,pc_dir,pc_del,pc_fs);flip_all(mx,my);}
else if(d==0x3F){render(menu,win,wx,wy,sel,0,0,0,0,0,pcol,psz,vpop,pc_dir,pc_del,pc_fs);flip_all(mx,my);}
else if(d==0x0E){
if(win==4&&cmd_len>0){cmd_len--;cmd_in[cmd_len]=0;}
else if(win==5&&note_len>0){note_len--;note_txt[note_len]=0;}
render(menu,win,wx,wy,sel,0,0,0,0,0,pcol,psz,vpop,pc_dir,pc_del,pc_fs);flip_all(mx,my);
} else if(d==0x1C){
if(win==4&&cmd_len>0)exec_cmd(&win);
else if(sel>0){win=(sel&1)?2:((sel&2)?3:((sel&4)?4:5));sel=0;}
else menu=!menu;
render(menu,win,wx,wy,sel,0,0,0,0,0,pcol,psz,vpop,pc_dir,pc_del,pc_fs);flip_all(mx,my);
} else {
u8 ch = lang ? k_ru[d] : (shift ? k_en_sh[d] : k_en[d]);
if(ch!=0){
if(win==4&&cmd_len<16){cmd_in[cmd_len++]=(char)ch;cmd_in[cmd_len]=0;}
else if(win==5&&note_len<88){note_txt[note_len++]=ch;note_txt[note_len]=0;}
render(menu,win,wx,wy,sel,0,0,0,0,0,pcol,psz,vpop,pc_dir,pc_del,pc_fs);flip_all(mx,my);
}
}
} else if(d==0x58)outb(0x64,0xFE);
}
}
}
}