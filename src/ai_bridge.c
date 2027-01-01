/* SPDX-License-Identifier: Apache-2.0 */
#include "ai_bridge.h"
#include <ollama_tags.h>
#include <llama_provider.h>
#include <http.h>
#include <string.h>
#include <stdlib.h>
#if defined(__has_include)
# if __has_include(<model_list.h>)
#  include <model_list.h>
# endif
#endif
#if TCL_MAJOR_VERSION >= 9
typedef Tcl_Size count_t;
#define IDE_CREATE_OBJ_COMMAND Tcl_CreateObjCommand2
#else
typedef int count_t;
#define IDE_CREATE_OBJ_COMMAND Tcl_CreateObjCommand
#endif
static int fail(Tcl_Interp *i,ide_provider_result code,long status)
{
    Tcl_Obj *parts[4]={Tcl_NewStringObj("IDE",-1),Tcl_NewStringObj("AI",-1),
        Tcl_NewIntObj(code),Tcl_NewLongObj(status)};
    Tcl_SetObjErrorCode(i,Tcl_NewListObj(4,parts));
    Tcl_SetObjResult(i,Tcl_NewStringObj(ide_provider_result_message(code),-1));
    return TCL_ERROR;
}
static int collect_event(ide_provider_event e,ide_provider_text t,void *arg)
{
    Tcl_Obj *events=arg;
    const char *name=e==IDE_PROVIDER_MODEL?"model":e==IDE_PROVIDER_CONTENT?"content":"done";
    Tcl_Obj *pair[2]={Tcl_NewStringObj(name,-1),
        Tcl_NewByteArrayObj((const unsigned char *)t.data,(count_t)t.len)};
    return Tcl_ListObjAppendElement(NULL,events,Tcl_NewListObj(2,pair))!=TCL_OK;
}
/* Inputs and event payloads are standard UTF-8 byte arrays, not Tcl's
 * internal modified UTF-8. Scripts use encoding convertto/convertfrom utf-8.
 * Synchronous, no event loop reentry, no evaluation of provider data. */
static int execute(Tcl_Obj *owned,ClientData data,Tcl_Interp *i,count_t objc,Tcl_Obj *const objv[])
{
    (void)data;
    static const char *const operations[]={"models","chat","stream","models_llama","chat_llama","stream_llama",NULL};
    static const char *const roles[]={"system","user","assistant",NULL};
    int op;
    long timeout;
    count_t url_len;
    if(objc!=4 && objc!=6) {
        Tcl_WrongNumArgs(i,1,objv,"models|chat|stream|models_llama|chat_llama|stream_llama url timeoutMs ?modelBytes messages?");
        return TCL_ERROR;
    }
    if(Tcl_GetIndexFromObj(i,objv[1],operations,"operation",TCL_EXACT,&op)!=TCL_OK ||
       Tcl_GetLongFromObj(i,objv[3],&timeout)!=TCL_OK) return TCL_ERROR;
    int use_llama=op>=3;
    if(use_llama) op-=3;
    if((op==0?objc!=4:objc!=6) || timeout<=0 || timeout>120000)
        return fail(i,IDE_PROVIDER_INVALID,0);
    Tcl_Obj *endpoint=Tcl_DuplicateObj(objv[2]);
    Tcl_ListObjAppendElement(NULL,owned,endpoint);
    const char *url=Tcl_GetStringFromObj(endpoint,&url_len);
    if(url_len<=0 || url_len>4096) return fail(i,IDE_PROVIDER_INVALID,0);
    /* Restrict endpoint syntax to printable ASCII; rejects embedded NUL
     * including Tcl modified UTF-8 and non-ASCII hostnames. */
    for(count_t k=0;k<url_len;++k)
        if((unsigned char)url[k]<=32 || (unsigned char)url[k]>=127)
            return fail(i,IDE_PROVIDER_INVALID,0);
    ide_provider_error error={0};
    ide_provider_request req={0};
    ide_provider_message messages[1024];
    req.operation=(ide_provider_operation)op;
    req.error=&error;
    if(op!=0) {
        count_t n, len;
        Tcl_Obj **items;
        Tcl_Obj *model=Tcl_DuplicateObj(objv[4]);
        Tcl_ListObjAppendElement(NULL,owned,model);
        req.model.data=(const char *)Tcl_GetByteArrayFromObj(model,&len);
        req.model.len=(size_t)len;
        if(Tcl_ListObjGetElements(i,objv[5],&n,&items)!=TCL_OK) return TCL_ERROR;
        if(n<=0 || n>1024) return fail(i,IDE_PROVIDER_INVALID,0);
        req.count=(size_t)n;
        req.messages=messages;
        for(count_t k=0;k<n;++k) {
            count_t fields;
            Tcl_Obj **pair;
            int role;
            if(Tcl_ListObjGetElements(i,items[k],&fields,&pair)!=TCL_OK) return TCL_ERROR;
            if(fields!=2) return fail(i,IDE_PROVIDER_INVALID,0);
            if(Tcl_GetIndexFromObj(i,pair[0],roles,"role",TCL_EXACT,&role)!=TCL_OK) return TCL_ERROR;
            messages[k].role=(ide_provider_role)role;
            Tcl_Obj *bytes=Tcl_DuplicateObj(pair[1]);
            Tcl_ListObjAppendElement(NULL,owned,bytes);
            messages[k].content.data=(const char *)Tcl_GetByteArrayFromObj(bytes,&len);
            messages[k].content.len=(size_t)len;
        }
    }
    ide_ollama_config cfg={op==0?url:NULL,timeout,op==0?NULL:url};
    ide_llama_config llama={op==0?url:NULL,timeout,op==0?NULL:url};
    ide_provider p=use_llama?ide_llama_provider(&llama):ide_ollama_provider(&cfg);
    Tcl_Obj *events=Tcl_NewListObj(0,NULL);
    Tcl_IncrRefCount(events);
    ide_provider_result rc=ide_provider_execute(&p,&req,collect_event,events);
    if(rc==IDE_PROVIDER_OK) Tcl_SetObjResult(i,events);
    Tcl_DecrRefCount(events);
    return rc==IDE_PROVIDER_OK?TCL_OK:fail(i,rc,error.http_status);
}
static int command(ClientData data,Tcl_Interp *i,count_t objc,Tcl_Obj *const objv[])
{
    Tcl_Obj *owned=Tcl_NewListObj(0,NULL);
    Tcl_IncrRefCount(owned);
    int rc=execute(owned,data,i,objc,objv);
    Tcl_DecrRefCount(owned);
    return rc;
}
/* The worker already yields a bounded NUL-separated byte catalog. This
 * command only ranks that existing catalog, never dispatches a provider. */
static int catalog_rank(ClientData data,Tcl_Interp *i,count_t objc,Tcl_Obj *const objv[])
{
    (void)data;
    if(objc==2 && !strcmp(Tcl_GetString(objv[1]),"supported")) {
#ifdef LIBAI_HAVE_MODEL_LIST_RANKED_INDICES
        Tcl_SetObjResult(i,Tcl_NewBooleanObj(1));
#else
        Tcl_SetObjResult(i,Tcl_NewBooleanObj(0));
#endif
        return TCL_OK;
    }
    if(objc!=3) {
        Tcl_WrongNumArgs(i,1,objv,"supported | catalogBytes queryBytes");
        return TCL_ERROR;
    }
#ifdef LIBAI_HAVE_MODEL_LIST_RANKED_INDICES
    count_t n,q;
    unsigned char *catalog=Tcl_GetByteArrayFromObj(objv[1],&n);
    unsigned char *query=Tcl_GetByteArrayFromObj(objv[2],&q);
    if(n<0 || n>1048576 || q<0 || q>1024 ||
       (q && memchr(query,0,(size_t)q))) return fail(i,IDE_PROVIDER_INVALID,0);
    size_t count=0,offset=0;
    while(offset<(size_t)n) {
        unsigned char *end=memchr(catalog+offset,0,(size_t)n-offset);
        if(!end || end==catalog+offset || ++count>8192)
            return fail(i,IDE_PROVIDER_INVALID,0);
        offset=(size_t)(end-catalog)+1;
    }
    libai_model_list_entry *entries=calloc(count?count:1,sizeof *entries);
    size_t *indices=calloc(count?count:1,sizeof *indices);
    if(!entries || !indices) {
        free(entries); free(indices);
        Tcl_SetObjResult(i,Tcl_NewStringObj("Cannot allocate model ranking",-1));
        return TCL_ERROR;
    }
    offset=0;
    for(size_t k=0;k<count;++k) {
        unsigned char *end=memchr(catalog+offset,0,(size_t)n-offset);
        entries[k]=(libai_model_list_entry){offset,(size_t)(end-catalog)-offset};
        offset=(size_t)(end-catalog)+1;
    }
    /* Borrow only for this synchronous call; the ranking reads the catalog. */
    libai_model_list list={(char *)catalog,(size_t)n,(size_t)n,entries,count,count};
    size_t required=0;
    int rc=libai_model_list_query_ranked_indices(&list,
        (ide_provider_text){(const char *)query,(size_t)q},LIBAI_MODEL_QUERY_ASCII_ICASE,
        indices,count,&required);
    Tcl_Obj *result=Tcl_NewListObj(0,NULL);
    Tcl_IncrRefCount(result);
    if(!rc) for(size_t k=0;k<required;++k) {
        if(Tcl_ListObjAppendElement(i,result,Tcl_NewWideIntObj((Tcl_WideInt)indices[k]))!=TCL_OK) {
            rc=-1; break;
        }
    }
    if(!rc) Tcl_SetObjResult(i,result);
    Tcl_DecrRefCount(result);
    free(entries); free(indices);
    if(rc) return fail(i,IDE_PROVIDER_INVALID,0);
    return TCL_OK;
#else
    Tcl_SetObjResult(i,Tcl_NewStringObj("Model ranking unavailable with this libai SDK",-1));
    return TCL_ERROR;
#endif
}
int ide_ai_register(Tcl_Interp *i)
{
    if(!IDE_CREATE_OBJ_COMMAND(i,"::ide::ai",command,NULL,NULL)) return TCL_ERROR;
    return IDE_CREATE_OBJ_COMMAND(i,"::ide::ai_catalog_rank",catalog_rank,NULL,NULL)?TCL_OK:TCL_ERROR;
}
