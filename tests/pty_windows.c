/* SPDX-License-Identifier: Apache-2.0 */
#define WIN32_LEAN_AND_MEAN
#include <windows.h>
#include <wchar.h>
int main(void)
{
    HANDLE in=GetStdHandle(STD_INPUT_HANDLE), out=GetStdHandle(STD_OUTPUT_HANDLE);
    DWORD mode, n;
    wchar_t line[64];
    if (!GetConsoleMode(in,&mode)) {
        /* Distinguish redirected standard handles from missing console attachment. */
        in=CreateFileW(L"CONIN$",GENERIC_READ|GENERIC_WRITE,FILE_SHARE_READ|FILE_SHARE_WRITE,NULL,OPEN_EXISTING,0,NULL);
        if (in==INVALID_HANDLE_VALUE) return 16;
        if (!GetConsoleMode(in,&mode)) return 17;
    }
    DWORD output_mode;
    if (!GetConsoleMode(out,&output_mode)) {
        out=CreateFileW(L"CONOUT$",GENERIC_READ|GENERIC_WRITE,FILE_SHARE_READ|FILE_SHARE_WRITE,NULL,OPEN_EXISTING,0,NULL);
        if (out==INVALID_HANDLE_VALUE) return 18;
    }
    if (!SetConsoleMode(in,mode|ENABLE_LINE_INPUT|ENABLE_PROCESSED_INPUT)) return 11;
    if (!WriteConsoleW(out,L"READY\r\n",7,&n,NULL)) return 12;
    if (!ReadConsoleW(in,line,63,&n,NULL)) return 13;
    if (n<6 || wmemcmp(line,L"sample",6)!=0) return 14;
    if (!WriteConsoleW(out,L"PTY_REPLY\r\n",11,&n,NULL)) return 15;
    return 0;
}
