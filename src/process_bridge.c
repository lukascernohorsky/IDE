/* SPDX-License-Identifier: Apache-2.0 */
#include <tcl.h>
#include <stdlib.h>
#include <string.h>
#include "process.h"
#if TCL_MAJOR_VERSION >= 9
typedef Tcl_Size count_t;
#define IDE_CREATE_OBJ_COMMAND Tcl_CreateObjCommand2
#else
typedef int count_t;
#define IDE_CREATE_OBJ_COMMAND Tcl_CreateObjCommand
#endif
typedef struct {
    ide_process *slots[4];
    /* Interpreter-owned scratch; Tcl copies each returned bytearray. */
    unsigned char poll_buffer[16384];
} pool;
static void cleanup(ClientData data)
{
    pool *s=data;
    for(int k=0;k<4;k++) ide_process_destroy(s->slots[k]);
    free(s);
}
static int fail(Tcl_Interp *i,const char *msg)
{
    Tcl_SetObjResult(i,Tcl_NewStringObj(msg,-1));
    return TCL_ERROR;
}
static int command(ClientData data,Tcl_Interp *i,count_t n,Tcl_Obj *const v[])
{
    pool *s=data;
    int slot,x,y;
    if(n<3) return fail(i,"Missing process arguments");
    const char *op=Tcl_GetString(v[1]);
    if(!strcmp(op,"start") && n>=5 && n<=132) {
        for(slot=0;slot<4 && s->slots[slot];slot++) {}
        if(slot==4) return fail(i,"Process limit reached");
        if(Tcl_GetIntFromObj(i,v[2],&x)!=TCL_OK || x<0 || x>2)
            return fail(i,"Invalid process mode");
        /* UTF-8 byte arrays from Tcl. Copy before accessing another object. */
        char *args[130]={0};
        int ok=1;
        for(int k=3;k<n;k++) {
            count_t len;
            const unsigned char *b=Tcl_GetByteArrayFromObj(v[k],&len);
            if(len<0 || len>65536 || memchr(b,0,(size_t)len)) {ok=0;break;}
            args[k-3]=malloc((size_t)len+1);
            if(!args[k-3]) {ok=0;break;}
            memcpy(args[k-3],b,(size_t)len);
            args[k-3][len]=0;
        }
        const char *av[129]={0};
        for(int k=4;k<n;k++) av[k-4]=args[k-3];
        int rc=ok?ide_process_start(&s->slots[slot],av,args[0],(ide_process_mode)x,80,24):-1;
        for(int k=0;k<130;k++) free(args[k]);
        if(rc) return fail(i,"Cannot launch executable or allocate terminal");
        Tcl_SetObjResult(i,Tcl_NewIntObj(slot));
        return TCL_OK;
    }
    if(Tcl_GetIntFromObj(i,v[2],&slot)!=TCL_OK || slot<0 || slot>=4 || !s->slots[slot])
        return fail(i,"Unknown process");
    ide_process *p=s->slots[slot];
    int rc=-1;
    if(!strcmp(op,"poll") && n==3) {
        ide_process_result r=ide_process_status(p);
        int size=ide_process_read(p,s->poll_buffer,sizeof s->poll_buffer);
        if(size<0) return fail(i,"Process output failed");
        Tcl_Obj *items[]={Tcl_NewByteArrayObj(s->poll_buffer,size),Tcl_NewIntObj(r.kind),
                          Tcl_NewWideIntObj((Tcl_WideInt)r.code)};
        Tcl_SetObjResult(i,Tcl_NewListObj(3,items));
        return TCL_OK;
    } else if(!strcmp(op,"write") && n==4) {
        count_t len;
        const unsigned char *b=Tcl_GetByteArrayFromObj(v[3],&len);
        if(len>=0 && len<=65536) rc=ide_process_write(p,b,(size_t)len);
    } else if(!strcmp(op,"eof") && n==3) rc=ide_process_close_input(p);
    else if(!strcmp(op,"resize") && n==5 && Tcl_GetIntFromObj(i,v[3],&x)==TCL_OK &&
            Tcl_GetIntFromObj(i,v[4],&y)==TCL_OK) rc=ide_process_resize(p,x,y);
    else if(!strcmp(op,"stop") && n==4 && Tcl_GetIntFromObj(i,v[3],&x)==TCL_OK)
        rc=ide_process_stop(p,x);
    else if(!strcmp(op,"release") && n==3) {
        ide_process_destroy(p);
        s->slots[slot]=NULL;
        return TCL_OK;
    }
    if(rc<0) return fail(i,"Process operation failed");
    Tcl_SetObjResult(i,Tcl_NewIntObj(rc));
    return TCL_OK;
}
int ide_process_register(Tcl_Interp *i)
{
    pool *s=calloc(1,sizeof *s);
    if(!s) return TCL_ERROR;
    if(!IDE_CREATE_OBJ_COMMAND(i,"::ide::native_process",command,s,cleanup)) {
        free(s); return TCL_ERROR;
    }
    return TCL_OK;
}
