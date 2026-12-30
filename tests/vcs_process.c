/* SPDX-License-Identifier: Apache-2.0 */
/* Native argv and byte-output regression used by VCS NUL framing. */
#define _XOPEN_SOURCE 700
#include "../src/process.h"
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#ifdef _WIN32
#include <windows.h>
#include <fcntl.h>
#include <io.h>
static char *executable(const char *arg)
{
    (void)arg;
    wchar_t path[32768];
    DWORD n=GetModuleFileNameW(NULL,path,32768);
    if (!n || n>=32768) return NULL;
    int size=WideCharToMultiByte(CP_UTF8,0,path,-1,NULL,0,NULL,NULL);
    char *result=size>0?malloc((size_t)size):NULL;
    if (result && !WideCharToMultiByte(CP_UTF8,0,path,-1,result,size,NULL,NULL)) {
        free(result); return NULL;
    }
    return result;
}
static void pause_poll(void) {Sleep(10);}
#else
#include <time.h>
static char *executable(const char *arg) {return realpath(arg,NULL);}
static void pause_poll(void) {struct timespec t={0,10000000}; (void)nanosleep(&t,NULL);}
#endif
static const unsigned char expected[]={0x52,0x20,0x20,0x00,0xff,0x01,0x00,0xc4,0x8c,0x00};
int main(int argc,char **argv)
{
    if (argc>1) {
        if (argc!=3 || strcmp(argv[1],"fixture") || strcmp(argv[2],"literal | & [x] \"quoted\"")) return 3;
#ifdef _WIN32
        if (_setmode(_fileno(stdout),_O_BINARY)<0) return 4;
#endif
        return fwrite(expected,1,sizeof expected,stdout)==sizeof expected?0:5;
    }
    char *exe=executable(argv[0]);
    if (!exe) return 6;
    char *cwd=malloc(strlen(exe)+1);
    if (!cwd) {free(exe);return 7;}
    strcpy(cwd,exe);
    char *slash=strrchr(cwd,'/');
#ifdef _WIN32
    char *back=strrchr(cwd,'\\');
    if (back && (!slash || back>slash)) slash=back;
#endif
    if (!slash) {free(cwd);free(exe);return 8;}
    slash[1]='\0';
    const char *args[]={exe,"fixture","literal | & [x] \"quoted\"",NULL};
    ide_process *p=NULL;
    int rc=ide_process_start(&p,args,cwd,IDE_PROCESS_BATCH,80,24);
    free(exe);free(cwd);
    if (rc) return 9;
    unsigned char data[128]; size_t used=0;
    int good=0,quiet=0;
    for (int i=0;i<1000;i++) {
        ide_process_result r=ide_process_status(p);
        int n=ide_process_read(p,data+used,sizeof data-used);
        if (n<0 || (size_t)n>sizeof data-used) break;
        used+=(size_t)n;
        if (used>sizeof expected) break;
        if (r.kind!=IDE_PROCESS_RUNNING) {
            quiet=n?0:quiet+1;
            if (quiet>=5) {
                good=r.kind==IDE_PROCESS_EXIT && r.code==0 && used==sizeof expected && !memcmp(data,expected,used);
                break;
            }
        }
        pause_poll();
    }
    ide_process_destroy(p);
    if (!good) {fputs("VCS native argv/byte output failure\n",stderr);return 1;}
    puts("VCS native argv/byte output passed");return 0;
}
