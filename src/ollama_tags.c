/* SPDX-License-Identifier: Apache-2.0 */
#include "ollama_tags.h"
#include "http.h"
#include "json.h"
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
static ide_provider_result models(void *ctx,const ide_provider_request *request,
    ide_provider_sink sink,void *arg)
{
    const ide_ollama_config *cfg=ctx;
    long status;
    (void)request;
    if(!cfg || !cfg->tags_url || cfg->timeout_ms<=0) return IDE_PROVIDER_INVALID;
    response r={malloc(IDE_JSON_MAX_BYTES),0};
    if(!r.data) return IDE_PROVIDER_FAILED;
    ide_provider_result result=IDE_PROVIDER_FAILED;
    if(ide_http_request(cfg->tags_url,NULL,0,cfg->timeout_ms,IDE_JSON_MAX_BYTES,
        collect,&r,&status)==IDE_HTTP_OK)
        result=ide_ollama_tags_decode(r.data,r.len,sink,arg);
    free(r.data);
    return result;
}
ide_provider ide_ollama_provider(ide_ollama_config *cfg)
{
    return (ide_provider){cfg,models,NULL,NULL};
}
