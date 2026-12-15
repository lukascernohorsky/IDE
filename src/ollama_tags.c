/* SPDX-License-Identifier: Apache-2.0 */
#include "ollama_tags.h"
#include "http.h"
#include "ndjson.h"
#include "json.h"
#include "ollama_json.h"
#include "ollama_request.h"
#include <stdlib.h>
#include <string.h>
typedef struct { char *data; size_t len; } response;
static int collect(const char *p,size_t n,void *arg)
{
    response *r=arg;
    if(n>IDE_JSON_MAX_BYTES-r->len) return -1;
    memcpy(r->data+r->len,p,n);
    r->len+=n;
    return 0;
}
typedef struct { ide_provider_sink sink; void *arg; const ide_cancel *cancel; } guarded_sink;
static int guarded_event(ide_provider_event e,ide_provider_text t,void *arg)
{
    guarded_sink *g=arg;
    if(ide_cancelled(g->cancel)) return -1;
    return g->sink(e,t,g->arg) || ide_cancelled(g->cancel);
}
static ide_provider_result models(void *ctx,const ide_provider_request *request,
    ide_provider_sink sink,void *arg)
{
    const ide_ollama_config *cfg=ctx;
    long status;
    if(!cfg || !cfg->tags_url || cfg->timeout_ms<=0) return IDE_PROVIDER_INVALID;
    response r={malloc(IDE_JSON_MAX_BYTES),0};
    if(!r.data) return IDE_PROVIDER_FAILED;
    ide_provider_result result=IDE_PROVIDER_FAILED;
    guarded_sink g={sink,arg,request->cancel};
    if(ide_http_request_cancel(cfg->tags_url,NULL,0,cfg->timeout_ms,IDE_JSON_MAX_BYTES,
        collect,&r,&status,request->cancel)==IDE_HTTP_OK)
        result=ide_ollama_tags_decode(r.data,r.len,guarded_event,&g);
    free(r.data);
    return ide_cancelled(request->cancel)?IDE_PROVIDER_CANCELLED:result;
}
typedef struct {
    ide_ndjson framing;
    ide_json_token *tokens;
    char *content, *error;
    ide_provider_sink sink;
    void *arg;
    int done;
    const ide_cancel *cancel;
} stream_state;
static int record(void *arg,const char *p,size_t n)
{
    stream_state *s=arg;
    ide_ollama_reply reply;
    if(ide_cancelled(s->cancel) || s->done || ide_ollama_decode(p,n,s->tokens,1024,s->content,
        IDE_JSON_MAX_BYTES+1u,s->error,IDE_JSON_MAX_BYTES+1u,&reply) ||
        reply.has_error || !reply.has_done || (!reply.has_content && !reply.done))
        return -1;
    if(reply.has_content && reply.content_len &&
        s->sink(IDE_PROVIDER_CONTENT,(ide_provider_text){s->content,reply.content_len},s->arg))
        return -1;
    if(ide_cancelled(s->cancel)) return -1;
    s->done=reply.done;
    return 0;
}
static int stream_receive(const char *p,size_t n,void *arg)
{
    stream_state *s=arg;
    return ide_ndjson_feed(&s->framing,p,n,record,s);
}
static ide_provider_result chat(void *ctx,const ide_provider_request *request,
    ide_provider_sink sink,void *arg)
{
    const ide_ollama_config *cfg=ctx;
    if(!cfg || !cfg->chat_url || cfg->timeout_ms<=0) return IDE_PROVIDER_INVALID;
    ide_provider_result result=IDE_PROVIDER_FAILED;
    ide_ollama_message *messages=malloc(request->count*sizeof *messages);
    char *body=malloc(IDE_JSON_MAX_BYTES+1u);
    response r={malloc(IDE_JSON_MAX_BYTES),0};
    ide_json_token *tokens=malloc(1024u*sizeof *tokens);
    char *content=malloc(IDE_JSON_MAX_BYTES+1u);
    char *error=malloc(IDE_JSON_MAX_BYTES+1u);
    size_t len;
    int streaming=request->operation==IDE_PROVIDER_STREAM;
    long status;
    ide_ollama_reply reply;
    if(!messages || !body || !r.data || !tokens || !content || !error) goto done;
    for(size_t i=0;i<request->count;++i) {
        const ide_provider_message *m=&request->messages[i];
        switch(m->role) {
        case IDE_PROVIDER_SYSTEM: messages[i].role=IDE_OLLAMA_SYSTEM; break;
        case IDE_PROVIDER_USER: messages[i].role=IDE_OLLAMA_USER; break;
        case IDE_PROVIDER_ASSISTANT: messages[i].role=IDE_OLLAMA_ASSISTANT; break;
        default: result=IDE_PROVIDER_INVALID; goto done;
        }
        messages[i].content=(ide_ollama_text){m->content.data,m->content.len};
    }
    if(ide_ollama_request((ide_ollama_text){request->model.data,request->model.len},
        messages,request->count,streaming,body,IDE_JSON_MAX_BYTES+1u,&len)) {
        result=IDE_PROVIDER_INVALID;
        goto done;
    }
    if(streaming) {
        stream_state s={0};
        s.tokens=tokens; s.content=content; s.error=error; s.sink=sink; s.arg=arg; s.cancel=request->cancel;
        ide_ndjson_init(&s.framing,r.data,IDE_JSON_MAX_BYTES);
        if(ide_http_request_cancel(cfg->chat_url,body,len,cfg->timeout_ms,IDE_JSON_MAX_BYTES,
            stream_receive,&s,&status,request->cancel)!=IDE_HTTP_OK || ide_ndjson_finish(&s.framing) ||
            !s.done || ide_cancelled(request->cancel) || sink(IDE_PROVIDER_DONE,(ide_provider_text){NULL,0},arg)) goto done;
        result=IDE_PROVIDER_OK;
        goto done;
    }
    if(ide_http_request_cancel(cfg->chat_url,body,len,cfg->timeout_ms,IDE_JSON_MAX_BYTES,
        collect,&r,&status,request->cancel)!=IDE_HTTP_OK) goto done;
    if(ide_ollama_decode(r.data,r.len,tokens,1024,content,IDE_JSON_MAX_BYTES+1u,
        error,IDE_JSON_MAX_BYTES+1u,&reply) || reply.has_error ||
        !reply.has_content || !reply.has_done || !reply.done) goto done;
    if(ide_cancelled(request->cancel) || sink(IDE_PROVIDER_CONTENT,(ide_provider_text){content,reply.content_len},arg) || ide_cancelled(request->cancel) ||
        sink(IDE_PROVIDER_DONE,(ide_provider_text){NULL,0},arg)) goto done;
    result=IDE_PROVIDER_OK;
done:
    free(error); free(content); free(tokens); free(r.data); free(body); free(messages);
    return ide_cancelled(request->cancel)?IDE_PROVIDER_CANCELLED:result;
}
ide_provider ide_ollama_provider(ide_ollama_config *cfg)
{
    return (ide_provider){cfg,models,chat,chat};
}
