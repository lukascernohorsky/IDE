/* SPDX-License-Identifier: Apache-2.0 */
#if !defined(_WIN32_WINNT) || _WIN32_WINNT < 0x0A00
#undef _WIN32_WINNT
#define _WIN32_WINNT 0x0A00
#endif
#define WIN32_LEAN_AND_MEAN
#include <windows.h>
#include <bcrypt.h>
#include <wchar.h>
#include <stdlib.h>
#include <string.h>
#include <stdint.h>
#include "process.h"

/* Load ConPTY at runtime, so pipe-based builds still work when the host does
 * not implement ConPTY. HPCON is an opaque HANDLE; older SDKs may omit it. */
#ifndef PROC_THREAD_ATTRIBUTE_PSEUDOCONSOLE
#define PROC_THREAD_ATTRIBUTE_PSEUDOCONSOLE ((DWORD_PTR)0x00020016)
#endif
typedef HRESULT (WINAPI *create_pc_fn)(COORD,HANDLE,HANDLE,DWORD,HANDLE *);
typedef HRESULT (WINAPI *resize_pc_fn)(HANDLE,COORD);
typedef void (WINAPI *close_pc_fn)(HANDLE);
struct ide_process {
    HANDLE process, job, input, output, console;
    resize_pc_fn resize_pc;
    close_pc_fn close_pc;
    OVERLAPPED write_op;
    unsigned char write_data[65536];
    int pending, terminal;
    ide_process_result status;
};
static void close_handle(HANDLE *h)
{
    if (*h && *h != INVALID_HANDLE_VALUE) CloseHandle(*h);
    *h=NULL;
}
static wchar_t *wide(const char *s)
{
    int n=MultiByteToWideChar(CP_UTF8,MB_ERR_INVALID_CHARS,s,-1,NULL,0);
    if (!n) return NULL;
    wchar_t *w=malloc((size_t)n*sizeof *w);
    if (w && !MultiByteToWideChar(CP_UTF8,MB_ERR_INVALID_CHARS,s,-1,w,n)) {
        free(w); w=NULL;
    }
    return w;
}
/* Standard Windows CRT argv quoting. Double backslashes before quotes and
 * the closing quote; no cmd.exe / PowerShell interpretation. */
static wchar_t *command_line(const char *const *argv)
{
    wchar_t *line=calloc(32768,sizeof *line);
    size_t n=0;
    if (!line) return NULL;
    for (size_t i=0;argv[i];++i) {
        wchar_t *w=wide(argv[i]);
        if (!w) goto fail;
        size_t slashes=0;
        if (n+2>=32767) {free(w);goto fail;}
        if (i) line[n++]=L' ';
        line[n++]=L'"';
        for(size_t j=0;;++j) {
            wchar_t c=w[j];
            if (c==L'\\') {++slashes;continue;}
            size_t copies=(c==L'"' || c==0)?2*slashes:slashes;
            if (n+copies+3>=32767) {free(w);goto fail;}
            while(copies--) line[n++]=L'\\';
            slashes=0;
            if(c==L'"') line[n++]=L'\\';
            if(!c) break;
            line[n++]=c;
        }
        line[n++]=L'"';
        free(w);
    }
    line[n]=0;
    return line;
fail:
    free(line);
    return NULL;
}
/* An overlapped, host-write / synchronous child-read pipe. ConPTY itself
 * requires synchronous handles. A randomized local name plus first-instance
 * and remote-client rejection avoids predictable shared pipe endpoints. */
static int input_pipe(HANDLE *host,HANDLE *child)
{
    unsigned char random[16];
    wchar_t name[96];
    if (BCryptGenRandom(NULL,random,sizeof(random),BCRYPT_USE_SYSTEM_PREFERRED_RNG)!=0) return -1;
    int n=swprintf(name,96,L"\\\\.\\pipe\\ide-%lu-",(unsigned long)GetCurrentProcessId());
    if(n<0) return -1;
    for(unsigned i=0;i<sizeof(random);++i) {
        n+=swprintf(name+n,96-(size_t)n,L"%02x",(unsigned)random[i]);
    }
    *host=CreateNamedPipeW(name,PIPE_ACCESS_OUTBOUND|FILE_FLAG_OVERLAPPED|FILE_FLAG_FIRST_PIPE_INSTANCE,
        PIPE_TYPE_BYTE|PIPE_READMODE_BYTE|PIPE_WAIT|PIPE_REJECT_REMOTE_CLIENTS,1,65536,65536,0,NULL);
    if(*host==INVALID_HANDLE_VALUE) return -1;
    SECURITY_ATTRIBUTES sa={sizeof(sa),NULL,TRUE};
    *child=CreateFileW(name,GENERIC_READ,0,&sa,OPEN_EXISTING,FILE_ATTRIBUTE_NORMAL,NULL);
    if(*child==INVALID_HANDLE_VALUE) return -1;
    OVERLAPPED connect={0};
    connect.hEvent=CreateEventW(NULL,TRUE,FALSE,NULL);
    if(!connect.hEvent) return -1;
    BOOL ok=ConnectNamedPipe(*host,&connect);
    DWORD error=ok?ERROR_SUCCESS:GetLastError();
    if(error==ERROR_IO_PENDING) {
        DWORD ignored;
        ok=GetOverlappedResult(*host,&connect,&ignored,TRUE);
        error=ok?ERROR_SUCCESS:GetLastError();
    }
    CloseHandle(connect.hEvent);
    return error==ERROR_SUCCESS || error==ERROR_PIPE_CONNECTED ? 0 : -1;
}
static int finish_write(ide_process *p)
{
    if (!p->pending) return 1;
    DWORD done;
    if (!GetOverlappedResult(p->input,&p->write_op,&done,FALSE)) {
        if(GetLastError()==ERROR_IO_INCOMPLETE) return 0;
        p->pending=0; return -1;
    }
    p->pending=0;
    return 1;
}
static void close_input(ide_process *p)
{
    if (p->pending && p->input) {
        DWORD ignored;
        (void)CancelIoEx(p->input,&p->write_op);
        (void)GetOverlappedResult(p->input,&p->write_op,&ignored,TRUE);
        p->pending=0;
    }
    close_handle(&p->input);
}
int ide_process_start(ide_process **out,const char *const *argv,const char *cwd,
                      ide_process_mode mode,int columns,int rows)
{
    *out=NULL;
    if(!argv||!argv[0]||!cwd||mode<IDE_PROCESS_BATCH||mode>IDE_PROCESS_TERMINAL||
       columns<1||columns>500||rows<1||rows>200) return -1;
    ide_process *p=calloc(1,sizeof *p);
    if(!p) return -1;
    p->terminal=mode==IDE_PROCESS_TERMINAL;
    HANDLE child_in=NULL, child_out=NULL;
    wchar_t *exe=wide(argv[0]), *dir=wide(cwd), *line=command_line(argv);
    STARTUPINFOEXW si={0};
    PROCESS_INFORMATION pi={0};
    SIZE_T bytes=0;
    int attr_initialized=0;
    SECURITY_ATTRIBUTES sa={sizeof(sa),NULL,TRUE};
    si.StartupInfo.cb=sizeof(si);
    if(!exe||!dir||!line) goto fail;
    /* Require an absolute .exe path; do not allow CreateProcess search or
     * implicitly execute scripts with the command processor. */
    size_t len=wcslen(exe);
    if(len<5 || _wcsicmp(exe+len-4,L".exe") != 0 ||
        !((exe[0] && exe[1]==L':' && (exe[2]==L'\\'||exe[2]==L'/')) ||
          (exe[0]==L'\\' && exe[1]==L'\\'))) goto fail;
    if(input_pipe(&p->input,&child_in)<0 ||
       !CreatePipe(&p->output,&child_out,&sa,65536) ||
       !SetHandleInformation(p->output,HANDLE_FLAG_INHERIT,0)) goto fail;
    p->write_op.hEvent=CreateEventW(NULL,TRUE,FALSE,NULL);
    if(!p->write_op.hEvent) goto fail;
    if(p->terminal) {
        HMODULE kernel=GetModuleHandleW(L"kernel32.dll");
        union {FARPROC raw; create_pc_fn typed;} create;
        union {FARPROC raw; resize_pc_fn typed;} resize;
        union {FARPROC raw; close_pc_fn typed;} close;
        create.raw=GetProcAddress(kernel,"CreatePseudoConsole");
        resize.raw=GetProcAddress(kernel,"ResizePseudoConsole");
        close.raw=GetProcAddress(kernel,"ClosePseudoConsole");
        p->resize_pc=resize.typed; p->close_pc=close.typed;
        if(!create.typed||!p->resize_pc||!p->close_pc) goto fail;
        COORD size={(SHORT)columns,(SHORT)rows};
        if(FAILED(create.typed(size,child_in,child_out,0,&p->console))) goto fail;
    }
    (void)InitializeProcThreadAttributeList(NULL,1,0,&bytes);
    if(!bytes) goto fail;
    si.lpAttributeList=malloc(bytes);
    if(!si.lpAttributeList || !InitializeProcThreadAttributeList(si.lpAttributeList,1,0,&bytes)) goto fail;
    attr_initialized=1;
    HANDLE inherit[2]={child_in,child_out};
    if(p->terminal) {
        if(!UpdateProcThreadAttribute(si.lpAttributeList,0,PROC_THREAD_ATTRIBUTE_PSEUDOCONSOLE,
            p->console,sizeof(p->console),NULL,NULL)) goto fail;
    } else {
        si.StartupInfo.dwFlags=STARTF_USESTDHANDLES;
        si.StartupInfo.hStdInput=child_in;
        si.StartupInfo.hStdOutput=si.StartupInfo.hStdError=child_out;
        if(!UpdateProcThreadAttribute(si.lpAttributeList,0,PROC_THREAD_ATTRIBUTE_HANDLE_LIST,
            inherit,sizeof(inherit),NULL,NULL)) goto fail;
    }
    /* Assign the suspended process before it can create descendants. */
    p->job=CreateJobObjectW(NULL,NULL);
    JOBOBJECT_EXTENDED_LIMIT_INFORMATION job={0};
    job.BasicLimitInformation.LimitFlags=JOB_OBJECT_LIMIT_KILL_ON_JOB_CLOSE;
    if(!p->job || !SetInformationJobObject(p->job,JobObjectExtendedLimitInformation,&job,sizeof(job))) goto fail;
    DWORD flags=EXTENDED_STARTUPINFO_PRESENT|CREATE_SUSPENDED|CREATE_UNICODE_ENVIRONMENT;
    if(!p->terminal) flags|=CREATE_NO_WINDOW;
    if(!CreateProcessW(exe,line,NULL,NULL,!p->terminal,flags,NULL,dir,&si.StartupInfo,&pi)) goto fail;
    p->process=pi.hProcess;
    if(!AssignProcessToJobObject(p->job,p->process) || ResumeThread(pi.hThread)==(DWORD)-1) goto fail;
    close_handle(&pi.hThread);
    close_handle(&child_in);close_handle(&child_out);
    if(mode==IDE_PROCESS_BATCH) close_input(p);
    DeleteProcThreadAttributeList(si.lpAttributeList);free(si.lpAttributeList);
    free(exe);free(dir);free(line);
    *out=p;
    return 0;
fail:
    if(p->process) (void)TerminateProcess(p->process,1);
    close_handle(&pi.hThread);
    close_handle(&child_in);close_handle(&child_out);
    if(attr_initialized) DeleteProcThreadAttributeList(si.lpAttributeList);
    free(si.lpAttributeList);
    free(exe);free(dir);free(line);
    ide_process_destroy(p);
    return -1;
}
int ide_process_read(ide_process *p,unsigned char *buf,size_t size)
{
    DWORD available=0,n=0;
    if(!p->output||!size) return 0;
    if(!PeekNamedPipe(p->output,NULL,0,NULL,&available,NULL))
        return GetLastError()==ERROR_BROKEN_PIPE?0:-1;
    if(!available) return 0;
    if(size>65536) size=65536;
    if(size>available) size=available;
    if(!ReadFile(p->output,buf,(DWORD)size,&n,NULL))
        return GetLastError()==ERROR_BROKEN_PIPE?0:-1;
    return (int)n;
}
int ide_process_write(ide_process *p,const unsigned char *buf,size_t size)
{
    if(!p->input) return -1;
    int ready=finish_write(p);
    if(ready<=0) return ready;
    if(size>sizeof(p->write_data)) size=sizeof(p->write_data);
    if(!size) return 0;
    memcpy(p->write_data,buf,size);
    ResetEvent(p->write_op.hEvent);
    DWORD n=0;
    if(WriteFile(p->input,p->write_data,(DWORD)size,&n,&p->write_op)) return (int)n;
    if(GetLastError()!=ERROR_IO_PENDING) return -1;
    p->pending=1;
    return (int)size; /* owned copy queued, one outstanding write at a time */
}
int ide_process_close_input(ide_process *p)
{
    if(p->terminal) return -1;
    int ready=finish_write(p);
    if(ready==0) return 1; /* caller retries after queued write */
    if(ready<0) return -1;
    close_input(p);
    return 0;
}
int ide_process_resize(ide_process *p,int columns,int rows)
{
    if(!p->terminal||columns<1||columns>500||rows<1||rows>200) return -1;
    COORD size={(SHORT)columns,(SHORT)rows};
    return SUCCEEDED(p->resize_pc(p->console,size))?0:-1;
}
ide_process_result ide_process_status(ide_process *p)
{
    if(p->status.kind!=IDE_PROCESS_RUNNING) return p->status;
    if(!p->process) return (ide_process_result){IDE_PROCESS_ERROR,ERROR_INVALID_HANDLE};
    DWORD wait=WaitForSingleObject(p->process,0),code;
    if(wait==WAIT_TIMEOUT) return p->status;
    if(wait!=WAIT_OBJECT_0||!GetExitCodeProcess(p->process,&code))
        p->status=(ide_process_result){IDE_PROCESS_ERROR,GetLastError()};
    else p->status=(ide_process_result){IDE_PROCESS_EXIT,code};
    return p->status;
}
int ide_process_stop(ide_process *p,int force)
{
    (void)force; /* Ctrl-C is terminal input; explicit stop terminates the job. */
    if(ide_process_status(p).kind!=IDE_PROCESS_RUNNING) return 0;
    return TerminateJobObject(p->job,130)?0:-1;
}
void ide_process_destroy(ide_process *p)
{
    if(!p) return;
    if(p->process && ide_process_status(p).kind==IDE_PROCESS_RUNNING)
        (void)TerminateProcess(p->process,130);
    /* Closing the job terminates its remaining processes. Close both host
     * channels before ClosePseudoConsole to avoid pre-24H2 teardown deadlocks. */
    close_handle(&p->job);
    close_input(p); close_handle(&p->output);
    if(p->console && p->close_pc) p->close_pc(p->console);
    close_handle(&p->process);
    close_handle(&p->write_op.hEvent);
    free(p);
}
