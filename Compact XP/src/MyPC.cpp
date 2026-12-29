#include <windows.h>
#include <shellapi.h>
#include <stdio.h>
#define ID_LIST 101
#define ID_BACK 102
#define ID_DEL  103
#define ID_UNDO 104
#define ID_FMT  105
#define ID_CONV 106
#define ID_PART 107
#define ID_PATH 108

HWND hList, hPath;
char curDir[260] = "";
char undoSrc[260] = "", undoBak[260] = "";

typedef DWORD (WINAPI *PFN_SHFormatDrive)(HWND, UINT, UINT, UINT);

void LoadItems() {
    SendMessageA(hList, LB_RESETCONTENT, 0, 0);
    SetWindowTextA(hPath, curDir[0] ? curDir : "My Computer (Drives)");
    if (!curDir[0]) {
        DWORD drives = GetLogicalDrives();
        for (int i = 0; i < 26; i++) {
            if (drives & (1 << i)) {
                char root[8]; wsprintfA(root, "%c:\\", 'A' + i);
                char fs[32] = "RAW"; ULARGE_INTEGER freeB, totB;
                GetVolumeInformationA(root, NULL, 0, NULL, NULL, NULL, fs, 32);
                char line[128];
                if (GetDiskFreeSpaceExA(root, &freeB, &totB, NULL)) {
                    wsprintfA(line, "[DRIVE] %s  [%s]  Free: %lu MB / %lu MB", root, fs, (DWORD)(freeB.QuadPart >> 20), (DWORD)(totB.QuadPart >> 20));
                } else {
                    wsprintfA(line, "[DRIVE] %s  [%s]", root, fs);
                }
                SendMessageA(hList, LB_ADDSTRING, 0, (LPARAM)line);
            }
        }
        return;
    }
    char mask[280]; wsprintfA(mask, "%s*.*", curDir);
    WIN32_FIND_DATAA fd;
    HANDLE h = FindFirstFileA(mask, &fd);
    if (h == INVALID_HANDLE_VALUE) return;
    do {
        if (fd.cFileName[0] == '.' && fd.cFileName[1] == 0) continue;
        char line[300];
        if (fd.dwFileAttributes & FILE_ATTRIBUTE_DIRECTORY) wsprintfA(line, "[DIR]  %s", fd.cFileName);
        else wsprintfA(line, "[FILE] %s  (%lu KB)", fd.cFileName, (fd.nFileSizeLow + 1023) / 1024);
        SendMessageA(hList, LB_ADDSTRING, 0, (LPARAM)line);
    } while (FindNextFileA(h, &fd));
    FindClose(h);
}

void GoBack() {
    int len = lstrlenA(curDir);
    if (len <= 3) { curDir[0] = 0; LoadItems(); return; }
    curDir[len - 1] = 0;
    char* sl = strrchr(curDir, '\\');
    if (sl) *(sl + 1) = 0; else curDir[0] = 0;
    LoadItems();
}

void OpenSelected() {
    int idx = (int)SendMessageA(hList, LB_GETCURSEL, 0, 0);
    if (idx < 0) return;
    char buf[300]; SendMessageA(hList, LB_GETTEXT, idx, (LPARAM)buf);
    if (strncmp(buf, "[DRIVE] ", 8) == 0) {
        lstrcpynA(curDir, buf + 8, 4);
        LoadItems();
    } else if (strncmp(buf, "[DIR]  ", 7) == 0) {
        char* name = buf + 7;
        if (lstrcmpA(name, "..") == 0) { GoBack(); return; }
        lstrcatA(curDir, name); lstrcatA(curDir, "\\");
        LoadItems();
    } else if (strncmp(buf, "[FILE] ", 7) == 0) {
        char name[260]; lstrcpyA(name, buf + 7);
        char* sp = strstr(name, "  ("); if (sp) *sp = 0;
        char full[280]; wsprintfA(full, "%s%s", curDir, name);
        ShellExecuteA(NULL, "open", full, NULL, curDir, SW_SHOWNORMAL);
    }
}

void DeleteSelected() {
    int idx = (int)SendMessageA(hList, LB_GETCURSEL, 0, 0);
    if (idx < 0 || !curDir[0]) return;
    char buf[300]; SendMessageA(hList, LB_GETTEXT, idx, (LPARAM)buf);
    if (strncmp(buf, "[FILE] ", 7) != 0) return;
    char name[260]; lstrcpyA(name, buf + 7);
    char* sp = strstr(name, "  ("); if (sp) *sp = 0;
    char full[280], bak[280];
    wsprintfA(full, "%s%s", curDir, name);
    CreateDirectoryA("C:\\User\\.trash", NULL);
    wsprintfA(bak, "C:\\User\\.trash\\%lu_%s", GetTickCount(), name);
    if (MoveFileA(full, bak)) {
        lstrcpyA(undoSrc, full); lstrcpyA(undoBak, bak);
        LoadItems();
    }
}

void UndoDelete() {
    if (undoBak[0] && MoveFileA(undoBak, undoSrc)) {
        undoBak[0] = 0; LoadItems();
    }
}

void FormatDrive(HWND hw) {
    int idx = (int)SendMessageA(hList, LB_GETCURSEL, 0, 0);
    if (idx < 0 || curDir[0]) { MessageBoxA(hw, "Select a drive in the root list first!", "MyPC", MB_ICONINFORMATION); return; }
    char buf[300]; SendMessageA(hList, LB_GETTEXT, idx, (LPARAM)buf);
    UINT drv = (buf[8] - 'A');
    HMODULE hSh = LoadLibraryA("shell32.dll");
    if (hSh) {
        PFN_SHFormatDrive fn = (PFN_SHFormatDrive)GetProcAddress(hSh, "SHFormatDrive");
        if (fn) fn(hw, drv, 0xFFFF, 0);
        FreeLibrary(hSh);
    }
    LoadItems();
}

void ConvertToNTFS(HWND hw) {
    int idx = (int)SendMessageA(hList, LB_GETCURSEL, 0, 0);
    if (idx < 0 || curDir[0]) { MessageBoxA(hw, "Select a FAT32 drive in the root list first!", "MyPC", MB_ICONINFORMATION); return; }
    char buf[300]; SendMessageA(hList, LB_GETTEXT, idx, (LPARAM)buf);
    char cmd[64]; wsprintfA(cmd, "/k convert %c: /FS:NTFS", buf[8]);
    ShellExecuteA(hw, "open", "cmd.exe", cmd, NULL, SW_SHOWNORMAL);
}

BOOL CALLBACK SetFontCb(HWND c, LPARAM f){ SendMessageA(c, WM_SETFONT, f, 0); return TRUE; }
LRESULT CALLBACK WndProc(HWND hw, UINT msg, WPARAM wp, LPARAM lp) {
    if (msg == WM_CREATE) {
        HFONT hf = (HFONT)GetStockObject(DEFAULT_GUI_FONT);
        CreateWindowA("BUTTON", "< Back", WS_CHILD|WS_VISIBLE, 8, 8, 60, 24, hw, (HMENU)ID_BACK, NULL, NULL);
        hPath = CreateWindowA("EDIT", "", WS_CHILD|WS_VISIBLE|WS_BORDER|ES_READONLY, 74, 8, 498, 24, hw, (HMENU)ID_PATH, NULL, NULL);
        CreateWindowA("BUTTON", "Delete", WS_CHILD|WS_VISIBLE, 8, 38, 70, 24, hw, (HMENU)ID_DEL, NULL, NULL);
        CreateWindowA("BUTTON", "Undo (Ctrl+Z)", WS_CHILD|WS_VISIBLE, 84, 38, 95, 24, hw, (HMENU)ID_UNDO, NULL, NULL);
        CreateWindowA("BUTTON", "Format Disk", WS_CHILD|WS_VISIBLE, 185, 38, 90, 24, hw, (HMENU)ID_FMT, NULL, NULL);
        CreateWindowA("BUTTON", "Convert NTFS", WS_CHILD|WS_VISIBLE, 281, 38, 95, 24, hw, (HMENU)ID_CONV, NULL, NULL);
        CreateWindowA("BUTTON", "Partition (DiskPart)", WS_CHILD|WS_VISIBLE, 382, 38, 125, 24, hw, (HMENU)ID_PART, NULL, NULL);
        hList = CreateWindowA("LISTBOX", "", WS_CHILD|WS_VISIBLE|WS_BORDER|WS_VSCROLL|LBS_NOTIFY, 8, 68, 564, 310, hw, (HMENU)ID_LIST, NULL, NULL);
        EnumChildWindows(hw, SetFontCb, (LPARAM)hf);
        LoadItems(); return 0;
    }
    if (msg == WM_COMMAND) {
        int id = LOWORD(wp);
        if (id == ID_BACK) GoBack();
        else if (id == ID_DEL) DeleteSelected();
        else if (id == ID_UNDO) UndoDelete();
        else if (id == ID_FMT) FormatDrive(hw);
        else if (id == ID_CONV) ConvertToNTFS(hw);
        else if (id == ID_PART) ShellExecuteA(hw, "open", "cmd.exe", "/k diskpart", NULL, SW_SHOWNORMAL);
        else if (id == ID_LIST && HIWORD(wp) == LBN_DBLCLK) OpenSelected();
        return 0;
    }
    if (msg == WM_DESTROY) { PostQuitMessage(0); return 0; }
    return DefWindowProcA(hw, msg, wp, lp);
}

int WINAPI WinMain(HINSTANCE hi, HINSTANCE hp, LPSTR lp, int ns) {
    WNDCLASSA wc = {0}; wc.lpfnWndProc = WndProc; wc.hInstance = hi;
    wc.hbrBackground = (HBRUSH)(COLOR_3DFACE + 1); wc.hCursor = LoadCursorA(NULL, IDC_ARROW);
    wc.lpszClassName = "ComapctMyPC"; RegisterClassA(&wc);
    HWND hw = CreateWindowA("ComapctMyPC", "MyPC - Explorer & Disk Manager", WS_OVERLAPPEDWINDOW|WS_VISIBLE, 120, 80, 595, 425, NULL, NULL, hi, NULL);
    MSG msg; while (GetMessageA(&msg, NULL, 0, 0)) { TranslateMessage(&msg); DispatchMessageA(&msg); }
    return 0;
}