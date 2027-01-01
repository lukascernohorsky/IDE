/* SPDX-License-Identifier: Apache-2.0 */
/* A bounded typed-data bridge. The application builds its own namespaced
 * parser, independent of the optional external libai archive. No Tcl
 * evaluation, callbacks or filesystem operations are performed here. */
#include <tcl.h>
#include <stdlib.h>
#include "json.h"
#include "json_strings.h"
#if TCL_MAJOR_VERSION >= 9
typedef Tcl_Size count_t;
#define IDE_CREATE_OBJ_COMMAND Tcl_CreateObjCommand2
#else
typedef int count_t;
#define IDE_CREATE_OBJ_COMMAND Tcl_CreateObjCommand
#endif
#define DESIGNER_MAX_TOKENS 65536u

int ide_designer_json_register(Tcl_Interp *);

static Tcl_Obj *decoded(const char *p, ide_json_token t)
{
    size_t cap=t.end-t.start+1,n=0;
    char *buf=malloc(cap);
    if(!buf) return NULL;
    if(decode(p,t,buf,cap,&n)) { free(buf); return NULL; }
    Tcl_Obj *o=Tcl_NewByteArrayObj((const unsigned char *)buf,(count_t)n);
    Tcl_IncrRefCount(o);
    free(buf);
    return o;
}

/* Return a held pair {kind value}. Object values are alternating raw UTF-8
 * key bytes and typed values, preserving duplicate keys for schema checking. */
static Tcl_Obj *node(Tcl_Interp *i,const char *p,const ide_json_token *t,size_t k)
{
    const char *kind=NULL;
    Tcl_Obj *v=NULL;
    switch(t[k].kind) {
    case IDE_JSON_OBJECT:
    case IDE_JSON_ARRAY:
        kind=t[k].kind==IDE_JSON_OBJECT?"object":"array";
        v=Tcl_NewListObj(0,NULL);
        Tcl_IncrRefCount(v);
        for(size_t j=k+1;j<t[k].next;) {
            if(t[k].kind==IDE_JSON_OBJECT) {
                Tcl_Obj *keyobj=decoded(p,t[j++]);
                if(!keyobj) goto fail;
                int rc=Tcl_ListObjAppendElement(i,v,keyobj);
                Tcl_DecrRefCount(keyobj);
                if(rc!=TCL_OK) goto fail;
            }
            Tcl_Obj *child=node(i,p,t,j);
            if(!child) goto fail;
            int rc=Tcl_ListObjAppendElement(i,v,child);
            Tcl_DecrRefCount(child);
            if(rc!=TCL_OK) goto fail;
            j=t[j].next;
        }
        break;
    case IDE_JSON_STRING:
        kind="string";
        v=decoded(p,t[k]);
        if(!v) return NULL;
        break;
    case IDE_JSON_NUMBER:
        kind="number";
        v=Tcl_NewStringObj(p+t[k].start,(count_t)(t[k].end-t[k].start));
        Tcl_IncrRefCount(v);
        break;
    case IDE_JSON_TRUE:
    case IDE_JSON_FALSE:
        kind="boolean";
        v=Tcl_NewBooleanObj(t[k].kind==IDE_JSON_TRUE);
        Tcl_IncrRefCount(v);
        break;
    case IDE_JSON_NULL:
        kind="null";
        v=Tcl_NewStringObj("",0);
        Tcl_IncrRefCount(v);
        break;
    }
    if(!kind || !v) return NULL;
    Tcl_Obj *pair[2]={Tcl_NewStringObj(kind,-1),v};
    Tcl_Obj *out=Tcl_NewListObj(2,pair);
    Tcl_IncrRefCount(out);
    Tcl_DecrRefCount(v);
    return out;
fail:
    Tcl_DecrRefCount(v);
    return NULL;
}
static int command(ClientData data,Tcl_Interp *i,count_t n,Tcl_Obj *const v[])
{
    (void)data;
    if(n!=2) { Tcl_WrongNumArgs(i,1,v,"utf8Bytes"); return TCL_ERROR; }
    count_t len=0;
    const unsigned char *p=Tcl_GetByteArrayFromObj(v[1],&len);
    if(len<=0 || (size_t)len>IDE_JSON_MAX_BYTES) goto fail;
    size_t cap=(size_t)len+1,count=0;
    if(cap>DESIGNER_MAX_TOKENS) cap=DESIGNER_MAX_TOKENS;
    ide_json_token *tokens=malloc(cap*sizeof(*tokens));
    if(!tokens) goto fail;
    if(ide_json_parse((const char *)p,(size_t)len,tokens,cap,&count)) {
        free(tokens);
        goto fail;
    }
    Tcl_Obj *out=node(i,(const char *)p,tokens,0);
    free(tokens);
    if(!out) goto fail;
    Tcl_SetObjResult(i,out);
    Tcl_DecrRefCount(out);
    return TCL_OK;
fail:
    Tcl_SetObjResult(i,Tcl_NewStringObj("Invalid or oversized designer JSON",-1));
    return TCL_ERROR;
}
int ide_designer_json_register(Tcl_Interp *i)
{
    return IDE_CREATE_OBJ_COMMAND(i,"::ide::designer_json_data",command,NULL,NULL)?TCL_OK:TCL_ERROR;
}
