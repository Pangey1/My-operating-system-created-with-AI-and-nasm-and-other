#include <windows.h>
#include <commdlg.h>
HWND hEdit; char curFile[260] = "";
void OpenTxt(HWND hw) {
    OPENFILENAMEA ofn = {sizeof(ofn)}; ofn.hwndOwner = hw; ofn.lpstrFilter = "All Files (*.*)\0*.*\0Text Files (*.txt)\0*.txt\0";
    ofn.lpstrFile = curFile; ofn.nMaxFile = 260; ofn.Flags = OFN_FILEMUSTEXIST;
    if(GetOpenFileNameA(&ofn)) {
        HANDLE hf = CreateFileA(curFile, GENERIC_READ, FILE_SHARE_READ, NULL, OPEN_EXISTING, 0, NULL);
        if(hf != INVALID_HANDLE_VALUE) {
            DWORD sz = GetFileSize(hf, NULL), rd; char* buf = (char*)GlobalAlloc(GPTR, sz + 1);
            ReadFile(hf, buf, sz, &rd, NULL); SetWindowTextA(hEdit, buf); GlobalFree(buf); CloseHandle(hf);
        }
    }
}
void SaveTxt(HWND hw, int saveAs) {
    if(saveAs || !curFile[0]) {
        OPENFILENAMEA ofn = {sizeof(ofn)}; ofn.hwndOwner = hw; ofn.lpstrFilter = "All Files (*.*)\0*.*\0Text Files (*.txt)\0*.txt\0C++ Source (*.cpp)\0*.cpp\0Batch Script (*.bat)\0*.bat\0";
        ofn.lpstrFile = curFile; ofn.nMaxFile = 260; ofn.Flags = OFN_OVERWRITEPROMPT;
        if(!GetSaveFileNameA(&ofn)) return;
    }
    int len = GetWindowTextLengthA(hEdit); char* buf = (char*)GlobalAlloc(GPTR, len + 1);
    GetWindowTextA(hEdit, buf, len + 1);
    HANDLE hf = CreateFileA(curFile, GENERIC_WRITE, 0, NULL, CREATE_ALWAYS, 0, NULL);
    if(hf != INVALID_HANDLE_VALUE) { DWORD wr; WriteFile(hf, buf, len, &wr, NULL); CloseHandle(hf); }
    GlobalFree(buf);
}
LRESULT CALLBACK WndProc(HWND hw, UINT msg, WPARAM wp, LPARAM lp) {
    if(msg == WM_CREATE) {
        HMENU hm = CreateMenu(), fm = CreatePopupMenu();
        AppendMenuA(fm, MF_STRING, 1, "Open...");
        AppendMenuA(fm, MF_STRING, 2, "Save");
        AppendMenuA(fm, MF_STRING, 3, "Save As (Any File)...");
        AppendMenuA(fm, MF_SEPARATOR, 0, NULL);
        AppendMenuA(fm, MF_STRING, 4, "Exit");
        AppendMenuA(hm, MF_POPUP, (UINT_PTR)fm, "File"); SetMenu(hw, hm);
        hEdit = CreateWindowA("EDIT", "", WS_CHILD|WS_VISIBLE|WS_VSCROLL|WS_HSCROLL|ES_MULTILINE|ES_AUTOVSCROLL|ES_AUTOHSCROLL, 0, 0, 500, 350, hw, NULL, NULL, NULL);
        SendMessageA(hEdit, WM_SETFONT, (WPARAM)GetStockObject(ANSI_FIXED_FONT), 0); return 0;
    }
    if(msg == WM_SIZE) { MoveWindow(hEdit, 0, 0, LOWORD(lp), HIWORD(lp), TRUE); return 0; }
    if(msg == WM_COMMAND) { int id=LOWORD(wp); if(id==1)OpenTxt(hw); else if(id==2)SaveTxt(hw,0); else if(id==3)SaveTxt(hw,1); else if(id==4)PostQuitMessage(0); return 0; }
    if(msg == WM_DESTROY) { PostQuitMessage(0); return 0; }
    return DefWindowProcA(hw, msg, wp, lp);
}
int WINAPI WinMain(HINSTANCE hi, HINSTANCE hp, LPSTR lp, int ns) {
    WNDCLASSA wc = {0}; wc.lpfnWndProc = WndProc; wc.hInstance = hi; wc.hCursor = LoadCursorA(NULL, IDC_ARROW);
    wc.lpszClassName = "NotePlusXP"; RegisterClassA(&wc);
    CreateWindowA("NotePlusXP", "Note+pad - Comapct XP", WS_OVERLAPPEDWINDOW|WS_VISIBLE, 150, 100, 540, 400, NULL, NULL, hi, NULL);
    MSG msg; while(GetMessageA(&msg, NULL, 0, 0)) { TranslateMessage(&msg); DispatchMessageA(&msg); } return 0;
}