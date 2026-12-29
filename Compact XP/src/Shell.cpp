#include <windows.h>
#include <shellapi.h>
#include <mmsystem.h>
#include <gdiplus.h>
#include <shlobj.h>
#define ID_START 101
#define ID_TMR 1
#define ID_APP 2000
struct Task{HWND h;char t[64];RECT r;};
struct Desk{char n[64],f[260];HICON ic;RECT r;};
struct Undo{char s[260],b[260];};
HWND hD,hT,hB,hC; Task tk[32]; int tkC=0; Desk dk[64]; int dkC=0,sel=-1;
char ap[64][260]; int apC=0; Undo un[32],rd[32]; int unT=0,rdT=0;
char clipFile[260]={0}, clipName[64]={0}; Gdiplus::Image* wpImg=0;

void ResolveLnk(const char* lnk, char* outPath) {
    lstrcpyA(outPath, lnk); IShellLinkA* psl;
    if(SUCCEEDED(CoCreateInstance(CLSID_ShellLink, NULL, CLSCTX_INPROC_SERVER, IID_IShellLinkA, (void**)&psl))) {
        IPersistFile* ppf;
        if(SUCCEEDED(psl->QueryInterface(IID_IPersistFile, (void**)&ppf))) {
            WCHAR wsz[260]; MultiByteToWideChar(CP_ACP, 0, lnk, -1, wsz, 260);
            if(SUCCEEDED(ppf->Load(wsz, STGM_READ))) { WIN32_FIND_DATAA wfd; psl->GetPath(outPath, 260, &wfd, 0); }
            ppf->Release();
        }
        psl->Release();
    }
}
void RunItem(const char* path) {
    char target[260]; int ln=lstrlenA(path);
    if(ln>4 && lstrcmpiA(path+ln-4,".lnk")==0) ResolveLnk(path, target); else lstrcpyA(target, path);
    ShellExecuteA(0, "open", target, 0, "C:\\User\\desktop", SW_SHOWNORMAL);
}
void RefD() {
    for(int i=0;i<dkC;i++) if(dk[i].ic) DestroyIcon(dk[i].ic);
    dkC=0; sel=-1; WIN32_FIND_DATAA fd;
    HANDLE h=FindFirstFileA("C:\\User\\desktop\\*.*",&fd);
    if(h==INVALID_HANDLE_VALUE) return;
    int x=20,y=20;
    do {
        if(fd.cFileName[0]=='.' || dkC>=64) continue;
        lstrcpynA(dk[dkC].n,fd.cFileName,64);
        int ln=lstrlenA(dk[dkC].n); if(ln>4 && lstrcmpiA(dk[dkC].n+ln-4,".lnk")==0) dk[dkC].n[ln-4]=0;
        wsprintfA(dk[dkC].f,"C:\\User\\desktop\\%s",fd.cFileName);
        SHFILEINFOA s={0}; SHGetFileInfoA(dk[dkC].f,0,&s,sizeof(s),SHGFI_ICON|SHGFI_LARGEICON);
        dk[dkC].ic = s.hIcon ? s.hIcon : LoadIconA(0,IDI_APPLICATION);
        SetRect(&dk[dkC].r,x,y,x+78,y+76);
        y+=86; if(y>GetSystemMetrics(SM_CYSCREEN)-110){y=20;x+=88;}
        dkC++;
    } while(FindNextFileA(h,&fd));
    FindClose(h);
}
void DelS() {
    if(sel<0||sel>=dkC) return;
    CreateDirectoryA("C:\\User\\.trash",0);
    char b[260]; wsprintfA(b,"C:\\User\\.trash\\%lu_%s",GetTickCount(),dk[sel].n);
    if(MoveFileA(dk[sel].f,b)) {
        if(unT<32){lstrcpyA(un[unT].s,dk[sel].f);lstrcpyA(un[unT].b,b);unT++;rdT=0;}
        PlaySoundA("C:\\System\\sounds\\xprecycl.wav",0,SND_FILENAME|SND_ASYNC);
        RefD(); InvalidateRect(hD,0,0);
    }
}
void DoUn(){ if(unT>0){unT--;if(MoveFileA(un[unT].b,un[unT].s)){if(rdT<32)rd[rdT++]=un[unT];RefD();InvalidateRect(hD,0,0);}} }
void DoRd(){ if(rdT>0){rdT--;if(MoveFileA(rd[rdT].s,rd[rdT].b)){if(unT<32)un[unT++]=rd[rdT];RefD();InvalidateRect(hD,0,0);}} }
void DoCopy(){ if(sel>=0&&sel<dkC){lstrcpyA(clipFile,dk[sel].f);lstrcpyA(clipName,dk[sel].n);} }
void DoPaste(){ if(clipFile[0]){char dst[260];wsprintfA(dst,"C:\\User\\desktop\\Copy_%s",clipName);CopyFileA(clipFile,dst,FALSE);RefD();InvalidateRect(hD,0,0);} }
void RefT() {
    tkC=0;
    for(HWND w=GetTopWindow(0);w&&tkC<32;w=GetWindow(w,GW_HWNDNEXT)){
        if(w==hD||w==hT||!IsWindowVisible(w)||GetWindow(w,GW_OWNER)||(GetWindowLongA(w,GWL_EXSTYLE)&WS_EX_TOOLWINDOW)) continue;
        char b[64]={0}; GetWindowTextA(w,b,63);
        if(b[0]){tk[tkC].h=w;lstrcpyA(tk[tkC].t,b);tkC++;}
    }
    InvalidateRect(hT,0,0);
}
void Menu() {
    PlaySoundA("C:\\System\\sounds\\xpmenu.wav",0,SND_FILENAME|SND_ASYNC);
    HMENU m=CreatePopupMenu(); apC=0; WIN32_FIND_DATAA fd;
    HANDLE h=FindFirstFileA("C:\\System\\apps\\*.exe",&fd);
    if(h!=INVALID_HANDLE_VALUE){
        do{ if(apC>=64)break; wsprintfA(ap[apC],"C:\\System\\apps\\%s",fd.cFileName); AppendMenuA(m,MF_STRING,ID_APP+apC,fd.cFileName); apC++; }while(FindNextFileA(h,&fd));
        FindClose(h);
    }
    AppendMenuA(m,MF_SEPARATOR,0,0); AppendMenuA(m,MF_STRING,1901,"Command Prompt"); AppendMenuA(m,MF_STRING,1902,"Shut Down");
    RECT r; GetWindowRect(hB,&r);
    int c=TrackPopupMenu(m,TPM_RETURNCMD|TPM_LEFTALIGN|TPM_BOTTOMALIGN,r.left,r.top,0,hT,0);
    DestroyMenu(m);
    if(c>=ID_APP&&c<ID_APP+apC) RunItem(ap[c-ID_APP]);
    else if(c==1901) RunItem("C:\\System\\apps\\cmd.exe");
    else if(c==1902) { PlaySoundA("C:\\System\\sounds\\xpshutdn.wav",0,SND_FILENAME|SND_SYNC); ExitWindowsEx(EWX_SHUTDOWN|EWX_FORCE,0); }
}
LRESULT CALLBACK DP(HWND w,UINT m,WPARAM wp,LPARAM lp) {
    if(m==WM_ERASEBKGND) return 1;
    if(m==WM_PAINT) {
        PAINTSTRUCT ps; HDC dc=BeginPaint(w,&ps); RECT rc; GetClientRect(w,&rc);
        HDC mdc=CreateCompatibleDC(dc); HBITMAP mbm=CreateCompatibleBitmap(dc,rc.right,rc.bottom);
        HGDIOBJ old=SelectObject(mdc,mbm);
        if(wpImg && wpImg->GetLastStatus()==Gdiplus::Ok){ Gdiplus::Graphics g(mdc); g.DrawImage(wpImg,0,0,rc.right,rc.bottom); }
        else { HBRUSH br=CreateSolidBrush(RGB(0,78,152)); FillRect(mdc,&rc,br); DeleteObject(br); }
        SetBkMode(mdc,TRANSPARENT); SetTextColor(mdc,RGB(255,255,255)); SelectObject(mdc,GetStockObject(DEFAULT_GUI_FONT));
        for(int i=0;i<dkC;i++){
            if(i==sel){ HBRUSH sb=CreateSolidBrush(RGB(49,106,197)); FillRect(mdc,&dk[i].r,sb); DeleteObject(sb); }
            DrawIcon(mdc,dk[i].r.left+23,dk[i].r.top+4,dk[i].ic);
            RECT tr={dk[i].r.left,dk[i].r.top+40,dk[i].r.right,dk[i].r.bottom};
            DrawTextA(mdc,dk[i].n,-1,&tr,DT_CENTER|DT_WORDBREAK|DT_NOPREFIX);
        }
        BitBlt(dc,0,0,rc.right,rc.bottom,mdc,0,0,SRCCOPY);
        SelectObject(mdc,old); DeleteObject(mbm); DeleteDC(mdc); EndPaint(w,&ps); return 0;
    }
    if(m==WM_LBUTTONDOWN){ POINT p={(short)LOWORD(lp),(short)HIWORD(lp)}; sel=-1; for(int i=0;i<dkC;i++)if(PtInRect(&dk[i].r,p)){sel=i;break;} InvalidateRect(w,0,0); return 0; }
    if(m==WM_LBUTTONDBLCLK){ POINT p={(short)LOWORD(lp),(short)HIWORD(lp)}; for(int i=0;i<dkC;i++)if(PtInRect(&dk[i].r,p))RunItem(dk[i].f); return 0; }
    if(m==WM_KEYDOWN){
        BOOL ct=(GetKeyState(VK_CONTROL)&0x8000)!=0;
        if(ct&&wp=='C') DoCopy(); else if(ct&&wp=='V') DoPaste(); else if(ct&&wp=='Z') DoUn(); else if(ct&&wp=='Y') DoRd();
        else if(wp==VK_DELETE) DelS(); else if(wp==VK_F5){ RefD(); InvalidateRect(w,0,0); } else if(wp==VK_RETURN&&sel>=0) RunItem(dk[sel].f);
        return 0;
    }
    if(m==WM_SYSKEYDOWN && wp==VK_F4) { ExitWindowsEx(EWX_SHUTDOWN|EWX_FORCE,0); return 0; }
    if(m==WM_RBUTTONUP){ RefD(); InvalidateRect(w,0,0); return 0; }
    return DefWindowProcA(w,m,wp,lp);
}
LRESULT CALLBACK TP(HWND w,UINT m,WPARAM wp,LPARAM lp) {
    if(m==WM_ERASEBKGND) return 1;
    if(m==WM_CREATE){
        hB=CreateWindowA("BUTTON","Start",WS_CHILD|WS_VISIBLE|BS_PUSHBUTTON,4,3,64,24,w,(HMENU)ID_START,0,0);
        hC=CreateWindowA("STATIC","00:00",WS_CHILD|WS_VISIBLE|SS_CENTER,GetSystemMetrics(SM_CXSCREEN)-62,7,56,18,w,0,0,0);
        HFONT hf=(HFONT)GetStockObject(DEFAULT_GUI_FONT); SendMessageA(hB,WM_SETFONT,(WPARAM)hf,0); SendMessageA(hC,WM_SETFONT,(WPARAM)hf,0);
        SetTimer(w,ID_TMR,1000,0); RegisterHotKey(w,1,MOD_WIN,'R'); RegisterHotKey(w,2,MOD_ALT,VK_F4); return 0;
    }
    if(m==WM_HOTKEY){
        if(wp==1) RunItem("C:\\System\\apps\\cmd.exe");
        if(wp==2){ HWND fg=GetForegroundWindow(); if(fg && fg!=hD && fg!=hT) PostMessageA(fg,WM_CLOSE,0,0); }
        return 0;
    }
    if(m==WM_TIMER&&wp==ID_TMR){ SYSTEMTIME st;GetLocalTime(&st);char tb[16];wsprintfA(tb,"%02d:%02d",st.wHour,st.wMinute);SetWindowTextA(hC,tb);RefT();return 0; }
    if(m==WM_COMMAND&&LOWORD(wp)==ID_START){ Menu(); return 0; }
    if(m==WM_PAINT){
        PAINTSTRUCT ps; HDC dc=BeginPaint(w,&ps); RECT rc; GetClientRect(w,&rc);
        FillRect(dc,&rc,(HBRUSH)(COLOR_3DFACE+1)); DrawEdge(dc,&rc,EDGE_RAISED,BF_TOP);
        SelectObject(dc,GetStockObject(DEFAULT_GUI_FONT)); SetBkMode(dc,TRANSPARENT);
        int x=76,mw=rc.right-145;
        if(tkC>0){
            int bw=mw/tkC; if(bw>150)bw=150; HWND fg=GetForegroundWindow();
            for(int i=0;i<tkC;i++){
                SetRect(&tk[i].r,x,3,x+bw-4,27); DrawEdge(dc,&tk[i].r,(tk[i].h==fg)?EDGE_SUNKEN:EDGE_RAISED,BF_RECT|BF_MIDDLE);
                RECT tr={x+6,6,x+bw-8,24}; DrawTextA(dc,tk[i].t,-1,&tr,DT_LEFT|DT_VCENTER|DT_SINGLELINE|DT_END_ELLIPSIS); x+=bw;
            }
        }
        EndPaint(w,&ps); return 0;
    }
    if(m==WM_LBUTTONDOWN){ POINT p={(short)LOWORD(lp),(short)HIWORD(lp)}; for(int i=0;i<tkC;i++)if(PtInRect(&tk[i].r,p)){if(IsIconic(tk[i].h))ShowWindow(tk[i].h,SW_RESTORE);SetForegroundWindow(tk[i].h);break;} return 0; }
    return DefWindowProcA(w,m,wp,lp);
}
int WINAPI WinMain(HINSTANCE hi,HINSTANCE hp,LPSTR lp,int ns) {
    CoInitialize(NULL); Gdiplus::GdiplusStartupInput gsi; ULONG_PTR gt; Gdiplus::GdiplusStartup(&gt,&gsi,0);
    wpImg=new Gdiplus::Image(L"C:\\System\\wallpaper.png");
    PlaySoundA("C:\\System\\sounds\\xpstart.wav",0,SND_FILENAME|SND_ASYNC);
    WNDCLASSA wc={0}; wc.lpfnWndProc=DP; wc.hInstance=hi; wc.style=CS_DBLCLKS; wc.hCursor=LoadCursorA(0,IDC_ARROW); wc.lpszClassName="Progman"; RegisterClassA(&wc);
    WNDCLASSA tw={0}; tw.lpfnWndProc=TP; tw.hInstance=hi; tw.hCursor=LoadCursorA(0,IDC_ARROW); tw.lpszClassName="Shell_TrayWnd"; RegisterClassA(&tw);
    int sw=GetSystemMetrics(SM_CXSCREEN),sh=GetSystemMetrics(SM_CYSCREEN);
    hD=CreateWindowExA(WS_EX_TOOLWINDOW,"Progman","Program Manager",WS_POPUP|WS_VISIBLE,0,0,sw,sh-30,0,0,hi,0);
    hT=CreateWindowExA(WS_EX_TOPMOST|WS_EX_TOOLWINDOW,"Shell_TrayWnd","",WS_POPUP|WS_VISIBLE,0,sh-30,sw,30,0,0,hi,0);
    RefD(); RefT(); MSG msg; while(GetMessageA(&msg,0,0,0)){ TranslateMessage(&msg); DispatchMessageA(&msg); } return 0;
}