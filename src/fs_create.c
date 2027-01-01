/* SPDX-License-Identifier: Apache-2.0 */
/* Exclusive project creation: never follow a child symlink or replace a
 * destination. The dialog supplies a native root/parent identity snapshot.
 * POSIX opens descendants relative to a stable directory fd. Windows pins
 * each checked directory handle without FILE_SHARE_DELETE through creation. */
/* Darwin's strict POSIX namespace hides its O_NOFOLLOW declaration.
 * Request the documented Darwin extension namespace before system headers;
 * never provide a zero-valued fallback for this required guard. */
#if defined(__APPLE__) && !defined(_DARWIN_C_SOURCE)
#define _DARWIN_C_SOURCE 1
#endif
#if !defined(_WIN32) && !defined(_POSIX_C_SOURCE)
#define _POSIX_C_SOURCE 200809L
#endif
#include <tcl.h>
#include <stdio.h>
#include <stdint.h>
#include <string.h>
#include <stdlib.h>
#include <inttypes.h>
#ifdef _WIN32
#include <windows.h>
#include <wchar.h>
#else
#include <fcntl.h>
#include <unistd.h>
#include <sys/stat.h>
#endif
#if TCL_MAJOR_VERSION >= 9
typedef Tcl_Size count_t;
#define IDE_CREATE_OBJ_COMMAND Tcl_CreateObjCommand2
#else
typedef int count_t;
#define IDE_CREATE_OBJ_COMMAND Tcl_CreateObjCommand
#endif
#define MAX_COMPONENTS 128
#define ID_SIZE 128

static int fail(Tcl_Interp *i,const char *s)
{
    Tcl_SetObjResult(i,Tcl_NewStringObj(s,-1));
    return TCL_ERROR;
}

static int leaf_valid(Tcl_Obj *o)
{
    count_t n;
    const unsigned char *p=(const unsigned char *)Tcl_GetStringFromObj(o,&n);
    if(n<=0 || (n==1 && p[0]=='.') || (n==2 && !memcmp(p,"..",2))) return 0;
    for(count_t k=0;k<n;++k)
        if(p[k]<32 || p[k]==127 || p[k]=='/' || p[k]=='\\' || p[k]==':') return 0;
    return 1;
}

#ifdef _WIN32
/* Tcl 8.6 uses UTF-16 code units; Tcl 9 may use full Unicode scalars.
 * Make native UTF-16 explicitly rather than passing modified Tcl UTF-8. */
static wchar_t *wide(Tcl_Obj *o)
{
    count_t n;
    const Tcl_UniChar *u=Tcl_GetUnicodeFromObj(o,&n);
    if(n<0 || n>32767) return NULL;
    wchar_t *r=malloc(((size_t)n*2+1)*sizeof *r);
    if(!r) return NULL;
    size_t j=0;
    for(count_t k=0;k<n;++k) {
        uint32_t c=(uint32_t)u[k];
        if(!c || c>0x10ffffu) goto bad;
        if(c>=0xd800u && c<=0xdbffu) {
            if(k+1>=n) goto bad;
            uint32_t tail=(uint32_t)u[k+1];
            if(tail<0xdc00u || tail>0xdfffu) goto bad;
            r[j++]=(wchar_t)c; r[j++]=(wchar_t)tail; ++k;
        } else if(c>=0xdc00u && c<=0xdfffu) goto bad;
        else if(c>0xffffu) {
            c-=0x10000u; r[j++]=(wchar_t)(0xd800u+(c>>10)); r[j++]=(wchar_t)(0xdc00u+(c&1023u));
        } else r[j++]=(wchar_t)c;
    }
    r[j]=0; return r;
bad:
    free(r); return NULL;
}
static int wide_leaf(const wchar_t *s)
{
    size_t n=wcslen(s);
    if(!n || n>255 || s[n-1]==L'.' || s[n-1]==L' ') return 0;
    for(size_t k=0;k<n;++k)
        if(s[k]<32 || s[k]==127 || wcschr(L"<>:\"/\\|?*",s[k])) return 0;
    wchar_t stem[16]; size_t a=0;
    while(a<n && a<15 && s[a]!=L'.') {
        wchar_t c=s[a]; stem[a++]=(c>=L'a' && c<=L'z')?c-32:c;
    }
    while(a && stem[a-1]==L' ') --a;
    stem[a]=0;
    if(!wcscmp(stem,L"CON") || !wcscmp(stem,L"PRN") || !wcscmp(stem,L"AUX") ||
       !wcscmp(stem,L"NUL") || !wcscmp(stem,L"CONIN$") || !wcscmp(stem,L"CONOUT$")) return 0;
    if(a==4 && (!wcsncmp(stem,L"COM",3) || !wcsncmp(stem,L"LPT",3)) &&
       ((stem[3]>=L'1' && stem[3]<=L'9') || stem[3]==0xb9 || stem[3]==0xb2 || stem[3]==0xb3)) return 0;
    return 1;
}
static HANDLE directory(const wchar_t *path,BY_HANDLE_FILE_INFORMATION *info)
{
    HANDLE h=CreateFileW(path,FILE_READ_ATTRIBUTES,FILE_SHARE_READ,
        NULL,OPEN_EXISTING,FILE_FLAG_BACKUP_SEMANTICS|FILE_FLAG_OPEN_REPARSE_POINT,NULL);
    if(h==INVALID_HANDLE_VALUE) return h;
    if(!GetFileInformationByHandle(h,info) || !(info->dwFileAttributes&FILE_ATTRIBUTE_DIRECTORY) ||
       (info->dwFileAttributes&FILE_ATTRIBUTE_REPARSE_POINT) ||
       (!info->nFileIndexHigh && !info->nFileIndexLow)) {
        CloseHandle(h); return INVALID_HANDLE_VALUE;
    }
    return h;
}
static int append_path(wchar_t *path,size_t cap,const wchar_t *part)
{
    size_t n=wcslen(path), m=wcslen(part);
    size_t sep=n && path[n-1]!=L'\\';
    if(m>=cap || n>=cap-m || sep>=cap-m-n) return -1;
    if(sep) path[n++]=L'\\';
    memcpy(path+n,part,(m+1)*sizeof *path);
    return 0;
}
static int create_native(Tcl_Interp *i,Tcl_Obj *root,count_t n,Tcl_Obj **parts,
    const char *expected,Tcl_Obj *leaf,int dir)
{
    wchar_t *r=wide(root),*path=calloc(32768,sizeof *path),*part=NULL;
    HANDLE handles[MAX_COMPONENTS+1]; size_t held=0; int rc=TCL_ERROR;
    BY_HANDLE_FILE_INFORMATION a,b; char id[ID_SIZE];
    const char *message="Destination directory changed or unavailable";
    if(!r || !path || wcslen(r)>=32768) goto done;
    for(size_t j=0;r[j];++j) if(r[j]==L'/') r[j]=L'\\';
    size_t len=wcslen(r);
    if(!((len>=3 && ((r[0]>=L'A'&&r[0]<=L'Z')||(r[0]>=L'a'&&r[0]<=L'z')) &&
          r[1]==L':' && r[2]==L'\\') ||
         (len>=5 && r[0]==L'\\' && r[1]==L'\\' && r[2]!=L'.' && r[2]!=L'?'))) goto done;
    wcscpy(path,r);
    handles[held]=directory(path,&a);
    if(handles[held]==INVALID_HANDLE_VALUE) goto done;
    ++held; b=a;
    for(count_t k=0;k<n;++k) {
        if(!leaf_valid(parts[k]) || !(part=wide(parts[k])) || !wide_leaf(part) ||
           append_path(path,32768,part)) goto done;
        free(part); part=NULL;
        handles[held]=directory(path,&b);
        if(handles[held]==INVALID_HANDLE_VALUE) goto done;
        ++held;
    }
    snprintf(id,sizeof id,"%08lx:%08lx:%08lx/%08lx:%08lx:%08lx",
        (unsigned long)a.dwVolumeSerialNumber,(unsigned long)a.nFileIndexHigh,(unsigned long)a.nFileIndexLow,
        (unsigned long)b.dwVolumeSerialNumber,(unsigned long)b.nFileIndexHigh,(unsigned long)b.nFileIndexLow);
    if(!leaf) {Tcl_SetObjResult(i,Tcl_NewStringObj(id,-1)); rc=TCL_OK; goto done;}
    if(strcmp(id,expected)) goto done;
    if(!leaf_valid(leaf) || !(part=wide(leaf)) || !wide_leaf(part) || append_path(path,32768,part)) {
        message="Invalid new name"; goto done;
    }
    message="Cannot create destination exclusively (already exists or unavailable)";
    if(dir) {if(!CreateDirectoryW(path,NULL)) goto done;}
    else {
        HANDLE f=CreateFileW(path,GENERIC_WRITE,0,NULL,CREATE_NEW,FILE_ATTRIBUTE_NORMAL,NULL);
        if(f==INVALID_HANDLE_VALUE) goto done;
        if(!CloseHandle(f)) {message="File creation completed but closing its handle failed; inspect destination"; goto done;}
    }
    rc=TCL_OK;
done:
    while(held) CloseHandle(handles[--held]);
    free(part); free(path); free(r);
    return rc==TCL_OK?TCL_OK:fail(i,message);
}
#else
/* Match Tcl's native filesystem encoding, rejecting lossy conversion. */
static int native(Tcl_Obj *o,Tcl_DString *d)
{
    count_t n;
    const char *s=Tcl_GetStringFromObj(o,&n);
    Tcl_DString test;
    Tcl_UtfToExternalDString(NULL,s,n,d);
    const char *p=Tcl_DStringValue(d);
    if(memchr(p,0,(size_t)Tcl_DStringLength(d))) return -1;
    Tcl_ExternalToUtfDString(NULL,p,Tcl_DStringLength(d),&test);
    int ok=Tcl_DStringLength(&test)==n && !memcmp(Tcl_DStringValue(&test),s,(size_t)n);
    Tcl_DStringFree(&test);
    return ok?0:-1;
}
static int create_native(Tcl_Interp *i,Tcl_Obj *root,count_t n,Tcl_Obj **parts,
    const char *expected,Tcl_Obj *leaf,int dir)
{
    Tcl_DString d;
    int fd=-1, next=-1, rc=TCL_ERROR;
    struct stat a,b; char id[ID_SIZE];
    const char *message="Destination directory changed or unavailable";
    Tcl_DStringInit(&d);
    if(native(root,&d) || Tcl_DStringValue(&d)[0]!='/') goto done;
    fd=open(Tcl_DStringValue(&d),O_RDONLY|O_DIRECTORY|O_NOFOLLOW|O_CLOEXEC);
    if(fd<0 || fstat(fd,&a)) goto done;
    b=a;
    for(count_t k=0;k<n;++k) {
        Tcl_DStringFree(&d); Tcl_DStringInit(&d);
        if(!leaf_valid(parts[k]) || native(parts[k],&d)) goto done;
        const char *name=Tcl_DStringValue(&d);
        if(!*name || strchr(name,'/') || !strcmp(name,".") || !strcmp(name,"..")) goto done;
        next=openat(fd,name,O_RDONLY|O_DIRECTORY|O_NOFOLLOW|O_CLOEXEC);
        if(next<0 || fstat(next,&b)) goto done;
        close(fd); fd=next; next=-1;
    }
    snprintf(id,sizeof id,"%" PRIuMAX ":%" PRIuMAX "/%" PRIuMAX ":%" PRIuMAX,
        (uintmax_t)a.st_dev,(uintmax_t)a.st_ino,(uintmax_t)b.st_dev,(uintmax_t)b.st_ino);
    if(!leaf) {Tcl_SetObjResult(i,Tcl_NewStringObj(id,-1)); rc=TCL_OK; goto done;}
    if(strcmp(id,expected)) goto done;
    Tcl_DStringFree(&d); Tcl_DStringInit(&d);
    if(!leaf_valid(leaf) || native(leaf,&d)) {message="Invalid new name"; goto done;}
    const char *name=Tcl_DStringValue(&d);
    if(!*name || strchr(name,'/') || !strcmp(name,".") || !strcmp(name,"..")) {
        message="Invalid new name"; goto done;
    }
    message="Cannot create destination exclusively (already exists or unavailable)";
    if(dir) {if(mkdirat(fd,name,0777)) goto done;}
    else {
        next=openat(fd,name,O_WRONLY|O_CREAT|O_EXCL|O_NOFOLLOW|O_CLOEXEC,0666);
        if(next<0) goto done;
        int closed=close(next); next=-1;
        if(closed) {message="File creation completed but closing its descriptor failed; inspect destination"; goto done;}
    }
    rc=TCL_OK;
done:
    if(next>=0) close(next);
    if(fd>=0) close(fd);
    Tcl_DStringFree(&d);
    return rc==TCL_OK?TCL_OK:fail(i,message);
}
#endif

static int command(ClientData data,Tcl_Interp *i,count_t objc,Tcl_Obj *const v[])
{
    (void)data;
    static const char *const ops[]={"prepare","create",NULL};
    static const char *const kinds[]={"file","directory",NULL};
    int op,kind=0; count_t n; Tcl_Obj **parts;
    if(objc<2 || Tcl_GetIndexFromObj(i,v[1],ops,"operation",TCL_EXACT,&op)!=TCL_OK ||
       (op==0?objc!=4:objc!=7)) {
        Tcl_WrongNumArgs(i,1,v,"prepare root components | create root components identity leaf file|directory");
        return TCL_ERROR;
    }
    if(Tcl_ListObjGetElements(i,v[3],&n,&parts)!=TCL_OK || n<0 || n>MAX_COMPONENTS)
        return fail(i,"Invalid destination components");
    const char *identity=NULL;
    if(op) {
        count_t len;
        if(Tcl_GetIndexFromObj(i,v[6],kinds,"kind",TCL_EXACT,&kind)!=TCL_OK) return TCL_ERROR;
        identity=Tcl_GetStringFromObj(v[4],&len);
        if(len<=0 || len>=ID_SIZE || memchr(identity,0,(size_t)len)) return fail(i,"Invalid destination identity");
    }
    return create_native(i,v[2],n,parts,identity,op?v[5]:NULL,kind);
}
/* Only the fixed conventional .git/HEAD path is readable here. No ref
 * resolution, repository configuration, command execution or fallback path. */
#define HEAD_LIMIT 4096
static int head_command(ClientData data,Tcl_Interp *i,count_t objc,Tcl_Obj *const v[])
{
    (void)data;
    if(objc!=2) {Tcl_WrongNumArgs(i,1,v,"root"); return TCL_ERROR;}
    unsigned char buf[HEAD_LIMIT+1];
    size_t used=0;
    int ok=0;
#ifdef _WIN32
    wchar_t *path=wide(v[1]),*full=calloc(32768,sizeof *full);
    HANDLE root=INVALID_HANDLE_VALUE,git=INVALID_HANDLE_VALUE,f=INVALID_HANDLE_VALUE;
    BY_HANDLE_FILE_INFORMATION info;
    if(!path || !full || wcslen(path)>=32768) goto done;
    for(size_t j=0;path[j];++j) if(path[j]==L'/') path[j]=L'\\';
    if(wcslen(path)<3 || !((path[0]>=L'A' && path[0]<=L'Z') ||
         (path[0]>=L'a' && path[0]<=L'z')) || path[1]!=L':' || path[2]!=L'\\') goto done;
    wchar_t drive[4]={path[0],L':',L'\\',0};
    UINT type=GetDriveTypeW(drive);
    if(type!=DRIVE_FIXED && type!=DRIVE_REMOVABLE && type!=DRIVE_RAMDISK) goto done;
    wcscpy(full,path);
    root=directory(full,&info);
    if(root==INVALID_HANDLE_VALUE || append_path(full,32768,L".git")) goto done;
    git=directory(full,&info);
    if(git==INVALID_HANDLE_VALUE || append_path(full,32768,L"HEAD")) goto done;
    f=CreateFileW(full,GENERIC_READ,FILE_SHARE_READ,NULL,OPEN_EXISTING,
        FILE_FLAG_OPEN_REPARSE_POINT,NULL);
    if(f==INVALID_HANDLE_VALUE || GetFileType(f)!=FILE_TYPE_DISK ||
       !GetFileInformationByHandle(f,&info) ||
       (info.dwFileAttributes&(FILE_ATTRIBUTE_DIRECTORY|FILE_ATTRIBUTE_REPARSE_POINT)) ||
       info.nNumberOfLinks!=1 || info.nFileSizeHigh || info.nFileSizeLow>HEAD_LIMIT) goto done;
    while(used<sizeof buf) {
        DWORD n=0;
        if(!ReadFile(f,buf+used,(DWORD)(sizeof buf-used),&n,NULL)) goto done;
        if(!n) break;
        used+=n;
    }
    ok=used<=HEAD_LIMIT;
done:
    if(f!=INVALID_HANDLE_VALUE) CloseHandle(f);
    if(git!=INVALID_HANDLE_VALUE) CloseHandle(git);
    if(root!=INVALID_HANDLE_VALUE) CloseHandle(root);
    free(full); free(path);
#else
    int root=-1,git=-1,f=-1;
    struct stat before,after;
    Tcl_DString d;
    Tcl_DStringInit(&d);
    if(native(v[1],&d) || Tcl_DStringValue(&d)[0]!='/') goto done;
    root=open(Tcl_DStringValue(&d),O_RDONLY|O_DIRECTORY|O_NOFOLLOW|O_CLOEXEC);
    if(root<0) goto done;
    git=openat(root,".git",O_RDONLY|O_DIRECTORY|O_NOFOLLOW|O_CLOEXEC);
    if(git<0 || fstatat(git,"HEAD",&before,AT_SYMLINK_NOFOLLOW) ||
       !S_ISREG(before.st_mode) || before.st_nlink!=1 || before.st_size>HEAD_LIMIT) goto done;
    f=openat(git,"HEAD",O_RDONLY|O_NOFOLLOW|O_CLOEXEC|O_NONBLOCK);
    if(f<0 || fstat(f,&after) || !S_ISREG(after.st_mode) || after.st_nlink!=1 ||
       after.st_dev!=before.st_dev || after.st_ino!=before.st_ino || after.st_size>HEAD_LIMIT) goto done;
    while(used<sizeof buf) {
        ssize_t n=read(f,buf+used,sizeof buf-used);
        if(n<0) goto done;
        if(!n) break;
        used+=(size_t)n;
    }
    ok=used<=HEAD_LIMIT;
done:
    if(f>=0) close(f);
    if(git>=0) close(git);
    if(root>=0) close(root);
    Tcl_DStringFree(&d);
#endif
    if(!ok) return fail(i,"Git HEAD unavailable or unsupported");
    Tcl_SetObjResult(i,Tcl_NewByteArrayObj(buf,(count_t)used));
    return TCL_OK;
}
int ide_fs_create_register(Tcl_Interp *i)
{
    return IDE_CREATE_OBJ_COMMAND(i,"::ide::fs_create",command,NULL,NULL) &&
        IDE_CREATE_OBJ_COMMAND(i,"::ide::git_head_data",head_command,NULL,NULL)?TCL_OK:TCL_ERROR;
}
