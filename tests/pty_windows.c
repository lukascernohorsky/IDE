/* SPDX-License-Identifier: Apache-2.0 */
#define WIN32_LEAN_AND_MEAN
#include <windows.h>
#include <wchar.h>
int main(void)
{
    HANDLE in=GetStdHandle(STD_INPUT_HANDLE), out=GetStdHandle(STD_OUTPUT_HANDLE);
    DWORD mode, n;
    wchar_t line[64];
    if (!GetConsoleMode(in,&mode)) return 10;
    if (!SetConsoleMode(in,mode|ENABLE_LINE_INPUT|ENABLE_PROCESSED_INPUT)) return 11;
    if (!WriteConsoleW(out,L"READY\r\n",7,&n,NULL)) return 12;
    if (!ReadConsoleW(in,line,63,&n,NULL)) return 13;
    if (n<6 || wmemcmp(line,L"sample",6)!=0) return 14;
    if (!WriteConsoleW(out,L"PTY_REPLY\r\n",11,&n,NULL)) return 15;
    return 0;
}
