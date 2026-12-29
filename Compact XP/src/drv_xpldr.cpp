#include <windows.h>
#include <mmsystem.h>
extern "C" __declspec(dllexport) LRESULT CALLBACK DriverProc(DWORD_PTR id, HDRVR h, UINT m, LPARAM p1, LPARAM p2) { if(m == DRV_LOAD || m == DRV_ENABLE || m == DRV_OPEN) return 0x434F4D50L; if(m == DRV_CLOSE || m == DRV_DISABLE || m == DRV_FREE) return 1L; return DefDriverProc(id, h, m, p1, p2); }
BOOL WINAPI DllMain(HINSTANCE h, DWORD r, LPVOID p) { return TRUE; }
