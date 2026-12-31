/* SPDX-License-Identifier: Apache-2.0 */
#include "ai_async.h"
#include <ollama_tags.h>
#include <llama_provider.h>
#include <stdlib.h>
#include <stdio.h>
#include <string.h>
#include <stdatomic.h>
#if defined(__has_include)
# if __has_include(<text_output.h>)
#  include <text_output.h>
# endif
#endif
#if defined(LIBAI_HAVE_COMPLETION_CACHE_DETAILS) && defined(LIBAI_HAVE_STOP_SEQUENCES)
#define IDE_HAVE_COMPLETION_DETAILS 1
#endif

#if TCL_MAJOR_VERSION >= 9
typedef Tcl_Size count_t;
#define IDE_CREATE_OBJ_COMMAND Tcl_CreateObjCommand2
#else
typedef int count_t;
#define IDE_CREATE_OBJ_COMMAND Tcl_CreateObjCommand
#endif
#define LIMIT 1048576u
#define MESSAGES 1024u

/* One joinable job per interpreter. No Tcl objects or interpreter access
 * from the worker. Output is append-only: release publication makes each
 * complete UTF-8 event visible to the main thread. The main thread alone
 * owns the read cursor. Memory is bounded even when the GUI does not poll. */
typedef struct {
    Tcl_ThreadId thread;
    ide_cancel cancel;
    ide_provider_error error;
    ide_provider_request request;
    ide_ollama_config config;
    ide_llama_config llama;
#ifdef LIBAI_HAVE_SAMPLING_OPTIONS
    libai_sampling_options sampling;
#endif
#ifdef LIBAI_HAVE_JSON_OBJECT_RESPONSE
    libai_response_format format;
#endif
#ifdef LIBAI_HAVE_STOP_SEQUENCES
    ide_chat_text stop_items[LIBAI_STOP_MAX_COUNT];
    char stop_bytes[LIBAI_STOP_MAX_COUNT][LIBAI_STOP_MAX_BYTES];
    size_t stop_count;
#endif
    int use_llama;
    int detailed;
#ifdef IDE_HAVE_COMPLETION_DETAILS
    libai_completion_details details;
#endif
    int metadata; /* 0 stream/list, 1 active runtime, 2 model metadata */
    ide_provider_message messages[MESSAGES];
    char url[4097];
    char input[LIMIT];
    char output[LIMIT];
    atomic_size_t published;
    atomic_bool finished;
    size_t read_offset;
#ifdef LIBAI_HAVE_TEXT_OUTPUT
    libai_text_metrics text_metrics;
    int text_metrics_known;
#endif
} job;
typedef struct { job *active; } state;

static int receive(ide_provider_event event,ide_provider_text data,void *arg)
{
    job *j=arg;
    if(ide_cancelled(&j->cancel)) return -1;
    if(event==IDE_PROVIDER_DONE) return 0;
    /* Model-list results use NUL-separated names; the tags decoder rejects
     * control characters in names. Stream content remains binary-safe. */
    size_t sep=event==IDE_PROVIDER_MODEL?1u:0u;
    if(j->request.operation==IDE_PROVIDER_MODELS ?
        event!=IDE_PROVIDER_MODEL : event!=IDE_PROVIDER_CONTENT) return -1;
    size_t n=atomic_load_explicit(&j->published,memory_order_relaxed);
    if(sep>LIMIT-n || data.len>LIMIT-n-sep) return -1;
    if(data.len) memcpy(j->output+n,data.data,data.len);
    if(sep) j->output[n+data.len]=0;
    atomic_store_explicit(&j->published,n+data.len+sep,memory_order_release);
    return 0;
}
#if defined(LIBAI_HAVE_OLLAMA_RUNTIME_CONTEXT) || defined(LIBAI_HAVE_OLLAMA_MODEL_CONTEXT)
static void metadata_pair(job *j,size_t first,size_t second)
{
    /* Publish a bounded ASCII pair only after the whole response validates. */
    int n=snprintf(j->output,sizeof j->output,"%zu %zu",first,second);
    if(n<0 || (size_t)n>=sizeof j->output)
        j->error.code=IDE_PROVIDER_INVALID;
    else atomic_store_explicit(&j->published,(size_t)n,memory_order_release);
}
#endif
static Tcl_ThreadCreateType worker(ClientData arg)
{
    job *j=arg;
    ide_provider_result provider_rc=IDE_PROVIDER_INVALID;
    ide_provider_sink sink=receive;
    void *sink_context=j;
#ifdef LIBAI_HAVE_TEXT_OUTPUT
    libai_text_output output;
    if(!j->metadata && j->request.operation==IDE_PROVIDER_STREAM &&
       !libai_text_output_init(&output,NULL,0,receive,j)) {
        sink=libai_text_output_sink;
        sink_context=&output;
    }
#endif
    if(j->metadata==1) {
#ifdef LIBAI_HAVE_OLLAMA_RUNTIME_CONTEXT
        libai_ollama_runtime_context observed;
        if(libai_ollama_runtime_query(j->url,j->config.timeout_ms,
                j->request.model,&j->cancel,&observed,&j->error)==IDE_PROVIDER_OK)
            metadata_pair(j,(size_t)observed.loaded,observed.runtime_limit);
#else
        j->error.code=IDE_PROVIDER_INVALID;
#endif
    } else if(j->metadata==2) {
#ifdef LIBAI_HAVE_OLLAMA_MODEL_CONTEXT
        libai_ollama_model_context observed;
        if(libai_ollama_model_context_query(j->url,j->config.timeout_ms,
                j->request.model,&j->cancel,&observed,&j->error)==IDE_PROVIDER_OK)
            metadata_pair(j,observed.model_limit,observed.serving_limit);
#else
        j->error.code=IDE_PROVIDER_INVALID;
#endif
    } else if(j->detailed) {
#ifdef IDE_HAVE_COMPLETION_DETAILS
        /* Explicit opt-in only. Worker-owned configs and details live
         * through completion; no alias to the legacy usage pointer. */
        const libai_ollama_stop_config o={
            .base={.transport=j->config,.sampling=j->sampling,.format=j->format},
            .stop={j->stop_items,j->stop_count}};
        const libai_llama_stop_config l={
            .base={.transport=j->llama,.sampling=j->sampling,.format=j->format},
            .stop={j->stop_items,j->stop_count}};
        provider_rc=j->use_llama?
            libai_llama_execute_detailed(&l,&j->request,&j->details,sink,sink_context):
            libai_ollama_execute_detailed(&o,&j->request,&j->details,sink,sink_context);
#else
        j->error.code=IDE_PROVIDER_INVALID;
#endif
    } else {
        ide_provider p;
#ifdef LIBAI_HAVE_JSON_OBJECT_RESPONSE
        libai_ollama_format_config ollama_format={.transport=j->config,.sampling=j->sampling,.format=j->format};
        libai_llama_format_config llama_format={.transport=j->llama,.sampling=j->sampling,.format=j->format};
#endif
#ifdef LIBAI_HAVE_SAMPLING_OPTIONS
        /* Worker-owned borrowed configurations live through execution;
         * zero generation flags preserve all other server defaults. */
        libai_ollama_sampling_config ollama={.transport=j->config,.sampling=j->sampling};
        libai_llama_sampling_config llama={.transport=j->llama,.sampling=j->sampling};
#ifdef LIBAI_HAVE_JSON_OBJECT_RESPONSE
#ifdef LIBAI_HAVE_STOP_SEQUENCES
        libai_stop_sequences stop={j->stop_items,j->stop_count};
        libai_ollama_stop_config ollama_stop={.base=ollama_format,.stop=stop};
        libai_llama_stop_config llama_stop={.base=llama_format,.stop=stop};
        if(j->stop_count) p=j->use_llama?libai_llama_provider_stop(&llama_stop):libai_ollama_provider_stop(&ollama_stop);
        else
#endif
        if(j->format==LIBAI_RESPONSE_JSON_OBJECT)
            p=j->use_llama?libai_llama_provider_format(&llama_format):libai_ollama_provider_format(&ollama_format);
        else
#endif
        if(j->sampling.enabled) p=j->use_llama?libai_llama_provider_sampling(&llama):libai_ollama_provider_sampling(&ollama);
        else
#endif
        p=j->use_llama?ide_llama_provider(&j->llama):ide_ollama_provider(&j->config);
        provider_rc=ide_provider_execute(&p,&j->request,sink,sink_context);
    }
    if(!j->metadata && provider_rc!=IDE_PROVIDER_OK) j->error.code=provider_rc;
#ifdef LIBAI_HAVE_TEXT_OUTPUT
    if(sink==libai_text_output_sink) {
        libai_text_output_result completed;
        if(!libai_text_output_finish(&output,provider_rc,&completed) &&
           completed.metrics.bytes==atomic_load_explicit(&j->published,memory_order_relaxed)) {
            j->text_metrics=completed.metrics;
            j->text_metrics_known=1;
        } else if(provider_rc==IDE_PROVIDER_OK) j->error.code=IDE_PROVIDER_PROTOCOL;
    }
#endif
    atomic_store_explicit(&j->finished,true,memory_order_release);
    Tcl_ExitThread(0);
    TCL_THREAD_CREATE_RETURN;
}
static void release_job(state *s)
{
    job *j=s->active;
    if(!j) return;
    ide_cancel_request(&j->cancel);
    /* Join before releasing copied inputs or global HTTP state. A valid
     * joinable thread is expected to join successfully; if it does not,
     * still wait for the worker to stop accessing its request storage. */
    /* Tcl 8.6 Windows join implementation writes through this pointer. */
    int exit_code=0;
    if(Tcl_JoinThread(j->thread,&exit_code)!=TCL_OK) {
        while(!atomic_load_explicit(&j->finished,memory_order_acquire))
            Tcl_Sleep(10);
    }
    free(j);
    s->active=NULL;
}
static void deleted(ClientData arg)
{
    state *s=arg;
    release_job(s);
    free(s);
}
static int failure(Tcl_Interp *i,ide_provider_result code)
{
    Tcl_Obj *parts[4]={Tcl_NewStringObj("IDE",-1),Tcl_NewStringObj("AI",-1),
        Tcl_NewIntObj(code),Tcl_NewIntObj(0)};
    Tcl_SetObjErrorCode(i,Tcl_NewListObj(4,parts));
    Tcl_SetObjResult(i,Tcl_NewStringObj(ide_provider_result_message(code),-1));
    return TCL_ERROR;
}
static int copy_bytes(Tcl_Obj *obj,job *j,size_t *used,ide_provider_text *out)
{
    count_t n;
    const unsigned char *p=Tcl_GetByteArrayFromObj(obj,&n);
    if(n<0 || (size_t)n>LIMIT-*used) return -1;
    out->data=j->input+*used;
    out->len=(size_t)n;
    if(n) memcpy(j->input+*used,p,(size_t)n);
    *used+=(size_t)n;
    return 0;
}
#ifdef LIBAI_HAVE_SAMPLING_OPTIONS
static int sampling_options(Tcl_Interp *i,Tcl_Obj *value,libai_sampling_options *out)
{
    count_t n;
    Tcl_Obj **items;
    if(Tcl_ListObjGetElements(i,value,&n,&items)!=TCL_OK || n<0 || n>8 || n%2) return -1;
    static const char *const keys[]={"temperature_milli","top_p_milli","top_k","seed",NULL};
    const unsigned flags[]={LIBAI_SAMPLING_TEMPERATURE,LIBAI_SAMPLING_TOP_P,LIBAI_SAMPLING_TOP_K,LIBAI_SAMPLING_SEED};
    const unsigned limits[]={2000,1000,INT_MAX,INT_MAX};
    for(count_t k=0;k<n;k+=2) {
        int field;
        count_t len,key_len;
        const char *text=Tcl_GetStringFromObj(items[k+1],&len);
        const char *key=Tcl_GetStringFromObj(items[k],&key_len);
        if(Tcl_GetIndexFromObj(i,items[k],keys,"sampling field",TCL_EXACT,&field)!=TCL_OK ||
            (size_t)key_len!=strlen(keys[field]) || memcmp(key,keys[field],(size_t)key_len) ||
            (out->enabled & flags[field]) || len<=0 || len>10 || (len>1 && text[0]=='0')) return -1;
        unsigned number=0;
        for(count_t j=0;j<len;++j) {
            if(text[j]<'0' || text[j]>'9') return -1;
            unsigned digit=(unsigned)(text[j]-'0');
            if(number>(limits[field]-digit)/10) return -1;
            number=number*10+digit;
        }
        out->enabled|=flags[field];
        switch(field) {
            case 0: out->temperature_milli=number; break;
            case 1: out->top_p_milli=number; break;
            case 2: out->top_k=number; break;
            case 3: out->seed=number; break;
            default: return -1;
        }
    }
    return libai_sampling_options_valid(*out)?0:-1;
}
#endif
#ifdef LIBAI_HAVE_STOP_SEQUENCES
static int stop_options(Tcl_Interp *i,Tcl_Obj *value,job *j)
{
    count_t n;
    Tcl_Obj **items;
    if(Tcl_ListObjGetElements(i,value,&n,&items)!=TCL_OK || n<0 || (size_t)n>LIBAI_STOP_MAX_COUNT) return -1;
    for(count_t k=0;k<n;++k) {
        count_t len;
        const unsigned char *bytes=Tcl_GetByteArrayFromObj(items[k],&len);
        if(len<=0 || (size_t)len>LIBAI_STOP_MAX_BYTES) return -1;
        memcpy(j->stop_bytes[k],bytes,(size_t)len);
        j->stop_items[k]=(ide_chat_text){j->stop_bytes[k],(size_t)len};
    }
    j->stop_count=(size_t)n;
    return libai_stop_sequences_valid((libai_stop_sequences){j->stop_items,j->stop_count})?0:-1;
}
#endif
static int start(state *s,Tcl_Interp *i,Tcl_Obj *const v[],int models,int use_llama,int metadata,Tcl_Obj *sampling,Tcl_Obj *format,Tcl_Obj *stops,int detailed)
{
    if(s->active) {
        Tcl_SetObjResult(i,Tcl_NewStringObj("AI request already active",-1));
        return TCL_ERROR;
    }
    count_t len,n=0;
    long timeout;
    Tcl_Obj **items=NULL;
    const char *url=Tcl_GetStringFromObj(v[2],&len);
    if(Tcl_GetLongFromObj(i,v[3],&timeout)!=TCL_OK ||
       (!models && !metadata && Tcl_ListObjGetElements(i,v[5],&n,&items)!=TCL_OK)) return TCL_ERROR;
    if(len<=0 || len>4096 || timeout<=0 || timeout>120000 || (!models && !metadata && (n<=0 || (size_t)n>MESSAGES)))
        return failure(i,IDE_PROVIDER_INVALID);
    for(count_t k=0;k<len;++k)
        if((unsigned char)url[k]<=32 || (unsigned char)url[k]>=127)
            return failure(i,IDE_PROVIDER_INVALID);
    job *j=calloc(1,sizeof *j);
    if(!j) return failure(i,IDE_PROVIDER_MEMORY);
    memcpy(j->url,url,(size_t)len);
    j->config=(ide_ollama_config){models?j->url:NULL,timeout,models?NULL:j->url};
    j->llama=(ide_llama_config){models?j->url:NULL,timeout,models?NULL:j->url};
    j->use_llama=use_llama;
    j->metadata=metadata;
    j->detailed=detailed;
#ifdef LIBAI_HAVE_SAMPLING_OPTIONS
    if(sampling && sampling_options(i,sampling,&j->sampling)) goto invalid;
#else
    if(sampling) goto invalid;
#endif
#ifdef LIBAI_HAVE_JSON_OBJECT_RESPONSE
    if(format) {
        count_t format_len;
        const char *name=Tcl_GetStringFromObj(format,&format_len);
        if(format_len==4 && !memcmp(name,"text",4)) j->format=LIBAI_RESPONSE_TEXT;
        else if(format_len==11 && !memcmp(name,"json_object",11)) j->format=LIBAI_RESPONSE_JSON_OBJECT;
        else goto invalid;
    }
#else
    if(format) goto invalid;
#endif
#ifdef LIBAI_HAVE_STOP_SEQUENCES
    if(stops && stop_options(i,stops,j)) goto invalid;
#else
    if(stops) goto invalid;
#endif
    ide_cancel_init(&j->cancel);
    atomic_init(&j->published,0);
    atomic_init(&j->finished,false);
    j->request.operation=models?IDE_PROVIDER_MODELS:IDE_PROVIDER_STREAM;
    j->request.messages=models?NULL:j->messages;
    j->request.count=(size_t)n;
    j->request.cancel=&j->cancel;
    j->request.error=&j->error;
    size_t used=0;
    if(!models && (copy_bytes(v[4],j,&used,&j->request.model) || !used)) goto invalid;
    if(metadata && used>1023) goto invalid;
    static const char *const roles[]={"system","user","assistant",NULL};
    for(count_t k=0;k<n;++k) {
        count_t fields;
        Tcl_Obj **pair;
        int role;
        if(Tcl_ListObjGetElements(i,items[k],&fields,&pair)!=TCL_OK) goto bad;
        if(fields!=2) goto invalid;
        if(Tcl_GetIndexFromObj(i,pair[0],roles,"role",TCL_EXACT,&role)!=TCL_OK) goto bad;
        j->messages[k].role=(ide_provider_role)role;
        if(copy_bytes(pair[1],j,&used,&j->messages[k].content)) goto invalid;
    }
    if(Tcl_CreateThread(&j->thread,worker,j,TCL_THREAD_STACK_DEFAULT,
                        TCL_THREAD_JOINABLE)!=TCL_OK) {
        free(j);
        Tcl_SetObjResult(i,Tcl_NewStringObj("Cannot start Tcl worker thread",-1));
        return TCL_ERROR;
    }
    s->active=j;
    return TCL_OK;
invalid:
    free(j);
    return failure(i,IDE_PROVIDER_INVALID);
bad:
    free(j);
    return TCL_ERROR;
}
#ifdef IDE_HAVE_COMPLETION_DETAILS
static Tcl_Obj *count_value(int known,size_t n)
{
    char bytes[3*sizeof(size_t)+1];
    if(!known) return Tcl_NewStringObj("",0);
    int k=snprintf(bytes,sizeof bytes,"%zu",n);
    return Tcl_NewStringObj(bytes,k);
}
#endif
static int command(ClientData arg,Tcl_Interp *i,count_t objc,Tcl_Obj *const objv[])
{
    state *s=arg;
    static const char *const ops[]={"start","poll","cancel","models","start_llama","models_llama","runtime","runtime_supported","model_context","model_context_supported","start_sampling","start_llama_sampling","sampling_supported","start_format","start_llama_format","format_supported","start_stop","start_llama_stop","stop_supported","poll_details","completion_supported","start_details","start_llama_details","poll_output","output_supported",NULL};
    int op;
    if(objc<2) goto usage;
    if(Tcl_GetIndexFromObj(i,objv[1],ops,"operation",TCL_EXACT,&op)!=TCL_OK)
        return TCL_ERROR;
    if(op==24) {
        if(objc!=2) goto usage;
#ifdef LIBAI_HAVE_TEXT_OUTPUT
        Tcl_SetObjResult(i,Tcl_NewBooleanObj(1));
#else
        Tcl_SetObjResult(i,Tcl_NewBooleanObj(0));
#endif
        return TCL_OK;
    }
    if(op==0 || op==4) {
        if(objc!=6) goto usage;
        return start(s,i,objv,0,op==4,0,NULL,NULL,NULL,0);
    }
    if(op==3 || op==5) {
        if(objc!=4) goto usage;
        return start(s,i,objv,1,op==5,0,NULL,NULL,NULL,0);
    }
    if(op==12) {
        if(objc!=2) goto usage;
#ifdef LIBAI_HAVE_SAMPLING_OPTIONS
        Tcl_SetObjResult(i,Tcl_NewBooleanObj(1));
#else
        Tcl_SetObjResult(i,Tcl_NewBooleanObj(0));
#endif
        return TCL_OK;
    }
    if(op==10 || op==11) {
        if(objc!=7) goto usage;
#ifdef LIBAI_HAVE_SAMPLING_OPTIONS
        return start(s,i,objv,0,op==11,0,objv[6],NULL,NULL,0);
#else
        Tcl_SetObjResult(i,Tcl_NewStringObj("Sampling options unavailable in this libai build",-1));
        return TCL_ERROR;
#endif
    }
    if(op==15) {
        if(objc!=2) goto usage;
#ifdef LIBAI_HAVE_JSON_OBJECT_RESPONSE
        Tcl_SetObjResult(i,Tcl_NewBooleanObj(1));
#else
        Tcl_SetObjResult(i,Tcl_NewBooleanObj(0));
#endif
        return TCL_OK;
    }
    if(op==13 || op==14) {
        if(objc!=8) goto usage;
#ifdef LIBAI_HAVE_JSON_OBJECT_RESPONSE
        return start(s,i,objv,0,op==14,0,objv[6],objv[7],NULL,0);
#else
        Tcl_SetObjResult(i,Tcl_NewStringObj("JSON response format unavailable in this libai build",-1));
        return TCL_ERROR;
#endif
    }
    if(op==18) {
        if(objc!=2) goto usage;
#ifdef LIBAI_HAVE_STOP_SEQUENCES
        Tcl_SetObjResult(i,Tcl_NewBooleanObj(1));
#else
        Tcl_SetObjResult(i,Tcl_NewBooleanObj(0));
#endif
        return TCL_OK;
    }
    if(op==16 || op==17) {
        if(objc!=9) goto usage;
#ifdef LIBAI_HAVE_STOP_SEQUENCES
        return start(s,i,objv,0,op==17,0,objv[6],objv[7],objv[8],0);
#else
        Tcl_SetObjResult(i,Tcl_NewStringObj("Stop sequences unavailable in this libai build",-1));
        return TCL_ERROR;
#endif
    }
    if(op==20) {
        if(objc!=2) goto usage;
#ifdef IDE_HAVE_COMPLETION_DETAILS
        Tcl_SetObjResult(i,Tcl_NewBooleanObj(1));
#else
        Tcl_SetObjResult(i,Tcl_NewBooleanObj(0));
#endif
        return TCL_OK;
    }
    if(op==21 || op==22) {
        if(objc!=9) goto usage;
#ifdef IDE_HAVE_COMPLETION_DETAILS
        return start(s,i,objv,0,op==22,0,objv[6],objv[7],objv[8],1);
#else
        Tcl_SetObjResult(i,Tcl_NewStringObj("Measured completion details unavailable in this libai build",-1));
        return TCL_ERROR;
#endif
    }
    if(op==7) {
        if(objc!=2) goto usage;
#ifdef LIBAI_HAVE_OLLAMA_RUNTIME_CONTEXT
        Tcl_SetObjResult(i,Tcl_NewBooleanObj(1));
#else
        Tcl_SetObjResult(i,Tcl_NewBooleanObj(0));
#endif
        return TCL_OK;
    }
    if(op==6) {
        if(objc!=5) goto usage;
#ifdef LIBAI_HAVE_OLLAMA_RUNTIME_CONTEXT
        return start(s,i,objv,0,0,1,NULL,NULL,NULL,0);
#else
        Tcl_SetObjResult(i,Tcl_NewStringObj("Runtime context unavailable in this libai build",-1));
        return TCL_ERROR;
#endif
    }
    if(op==9) {
        if(objc!=2) goto usage;
#ifdef LIBAI_HAVE_OLLAMA_MODEL_CONTEXT
        Tcl_SetObjResult(i,Tcl_NewBooleanObj(1));
#else
        Tcl_SetObjResult(i,Tcl_NewBooleanObj(0));
#endif
        return TCL_OK;
    }
    if(op==8) {
        if(objc!=5) goto usage;
#ifdef LIBAI_HAVE_OLLAMA_MODEL_CONTEXT
        return start(s,i,objv,0,0,2,NULL,NULL,NULL,0);
#else
        Tcl_SetObjResult(i,Tcl_NewStringObj("Model context unavailable in this libai build",-1));
        return TCL_ERROR;
#endif
    }
    if(objc!=2) goto usage;
    job *j=s->active;
    if(!j) {
        Tcl_SetObjResult(i,Tcl_NewStringObj("No active AI request",-1));
        return TCL_ERROR;
    }
    if(op==2) {
        ide_cancel_request(&j->cancel);
        return TCL_OK;
    }
    /* Read finished first; when true the subsequent publication load
     * includes the final bytes and the diagnostic is immutable. */
    bool done=atomic_load_explicit(&j->finished,memory_order_acquire);
    size_t end=atomic_load_explicit(&j->published,memory_order_acquire);
    Tcl_Obj *parts[7]={
        Tcl_NewByteArrayObj((const unsigned char *)j->output+j->read_offset,
                            (count_t)(end-j->read_offset)),
        Tcl_NewBooleanObj(done),
        Tcl_NewIntObj(done?j->error.code:0),
        Tcl_NewLongObj(done?j->error.http_status:0),
        Tcl_NewStringObj(done?ide_provider_result_message(j->error.code):"",-1)
    };
    j->read_offset=end;
    if(op==19 || op==23) {
        Tcl_Obj *detail=Tcl_NewListObj(0,NULL);
#ifdef IDE_HAVE_COMPLETION_DETAILS
        if(done && j->detailed && j->error.code==IDE_PROVIDER_OK &&
                j->request.operation==IDE_PROVIDER_STREAM && !ide_cancelled(&j->cancel)) {
            const libai_completion_details *d=&j->details;
            size_t uncached=0;
            int have=libai_completion_uncached_input(d,&uncached)==0;
            Tcl_Obj *v[4]={
                count_value((d->usage.known&LIBAI_USAGE_INPUT)!=0,d->usage.input),
                count_value((d->usage.known&LIBAI_USAGE_OUTPUT)!=0,d->usage.output),
                count_value(d->cached_input_known==1u,d->cached_input),
                count_value(have,uncached)
            };
            for(size_t k=0;k<4;++k) Tcl_ListObjAppendElement(i,detail,v[k]);
        }
#endif
        parts[5]=detail;
    }
    if(op==23) {
        Tcl_Obj *metrics=Tcl_NewListObj(0,NULL);
#ifdef LIBAI_HAVE_TEXT_OUTPUT
        if(done && j->text_metrics_known && j->error.code==IDE_PROVIDER_OK &&
           !ide_cancelled(&j->cancel)) {
            const libai_text_metrics *m=&j->text_metrics;
            Tcl_Obj *v[4]={Tcl_NewWideIntObj((Tcl_WideInt)m->bytes),
                Tcl_NewWideIntObj((Tcl_WideInt)m->line_breaks),
                Tcl_NewWideIntObj((Tcl_WideInt)m->lines),Tcl_NewBooleanObj(m->ends_with_lf)};
            for(size_t k=0;k<4;++k) Tcl_ListObjAppendElement(i,metrics,v[k]);
        }
#endif
        parts[6]=metrics;
    }
    Tcl_SetObjResult(i,Tcl_NewListObj(op==23?7:op==19?6:5,parts));
    if(done) release_job(s);
    return TCL_OK;
usage:
    Tcl_WrongNumArgs(i,1,objv,"start|start_llama url timeoutMs modelBytes messages | models|models_llama url timeoutMs | runtime url timeoutMs modelBytes | runtime_supported | model_context url timeoutMs modelBytes | model_context_supported | start_sampling|start_llama_sampling url timeoutMs modelBytes messages sampling | sampling_supported | start_format|start_llama_format url timeoutMs modelBytes messages sampling format | format_supported | start_stop|start_llama_stop url timeoutMs modelBytes messages sampling format stopBytesList | stop_supported | start_details|start_llama_details url timeoutMs modelBytes messages sampling format stopBytesList | completion_supported | output_supported | poll|poll_details|poll_output | cancel");
    return TCL_ERROR;
}
int ide_ai_async_register(Tcl_Interp *i)
{
    state *s=calloc(1,sizeof *s);
    if(!s) return TCL_ERROR;
    if(!IDE_CREATE_OBJ_COMMAND(i,"::ide::ai_async",command,s,deleted)) {
        free(s);
        return TCL_ERROR;
    }
    return TCL_OK;
}
