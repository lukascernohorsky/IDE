/* SPDX-License-Identifier: Apache-2.0 */
#include "provider.h"
#define MAX_BYTES 1048576u
#define MAX_MESSAGES 1024u
ide_provider_result ide_provider_execute(const ide_provider *p, const ide_provider_request *r,
    ide_provider_sink sink, void *arg)
{
    ide_provider_run run;
    if (!p || !r || !sink) return IDE_PROVIDER_INVALID;
    switch (r->operation) {
    case IDE_PROVIDER_MODELS:
        if (r->model.len || r->count || r->messages) return IDE_PROVIDER_INVALID;
        run=p->models;
        break;
    case IDE_PROVIDER_CHAT:
    case IDE_PROVIDER_STREAM: {
        size_t remaining=MAX_BYTES;
        if (!r->model.data || !r->model.len || r->model.len>remaining ||
            !r->messages || !r->count || r->count>MAX_MESSAGES)
            return IDE_PROVIDER_INVALID;
        remaining-=r->model.len;
        for (size_t i=0;i<r->count;++i) {
            const ide_provider_message *m=&r->messages[i];
            if ((unsigned)m->role>IDE_PROVIDER_ASSISTANT ||
                (!m->content.data && m->content.len) || m->content.len>remaining)
                return IDE_PROVIDER_INVALID;
            remaining-=m->content.len;
        }
        run=r->operation==IDE_PROVIDER_CHAT?p->chat:p->stream;
        break;
    }
    default: return IDE_PROVIDER_INVALID;
    }
    if (!run) return IDE_PROVIDER_UNSUPPORTED;
    if(ide_cancelled(r->cancel)) return IDE_PROVIDER_CANCELLED;
    return run(p->context,r,sink,arg);
}
