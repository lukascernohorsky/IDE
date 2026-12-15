/* SPDX-License-Identifier: Apache-2.0 */
#include "ollama_json.h"
#include <string.h>

/* Iterate decoded bytes of a previously validated string. */
typedef struct {
    const unsigned char *p;
    size_t i, end;
    unsigned char pending[4];
    unsigned pos, len;
} reader;
static reader read_token(const char *p, ide_json_token t)
{
    reader r = {0};
    r.p = (const unsigned char *)p;
    r.i = t.start + 1;
    r.end = t.end - 1;
    return r;
}
static unsigned hex(reader *r)
{
    unsigned v = 0;
    for (unsigned j = 0; j < 4; ++j) {
        unsigned c = r->p[r->i++];
        v = v * 16 + (c <= '9' ? c-'0' :
            c <= 'F' ? c-'A'+10 : c-'a'+10);
    }
    return v;
}
static int byte(reader *r)
{
    if (r->pos < r->len) return r->pending[r->pos++];
    if (r->i == r->end) return -1;
    unsigned c = r->p[r->i++];
    if (c != '\\') return (int)c;
    c = r->p[r->i++];
    switch (c) {
    case 'b': return 8;
    case 'f': return 12;
    case 'n': return 10;
    case 'r': return 13;
    case 't': return 9;
    case 'u':
        c = hex(r);
        if (c >= 0xd800 && c <= 0xdbff) {
            r->i += 2;
            c = 0x10000 + ((c-0xd800)<<10) + hex(r)-0xdc00;
        }
        if (c < 128) return (int)c;
        r->len = c < 0x800 ? 2 : c < 0x10000 ? 3 : 4;
        for (unsigned j = r->len-1; j > 0; --j) {
            r->pending[j] = (unsigned char)(0x80 | (c & 63));
            c >>= 6;
        }
        r->pending[0] = (unsigned char)((r->len == 2 ? 0xc0 :
            r->len == 3 ? 0xe0 : 0xf0) | c);
        r->pos = 1;
        return r->pending[0];
    default: return (int)c;
    }
}
static int equal(reader a, reader b)
{
    int x, y;
    do { x = byte(&a); y = byte(&b); } while (x == y && x >= 0);
    return x == y;
}
static int key(const char *p, ide_json_token t, const char *name)
{
    reader r = read_token(p,t);
    while (*name) if (byte(&r) != (unsigned char)*name++) return 0;
    return byte(&r) == -1;
}
static int decode(const char *p, ide_json_token t, char *out,
    size_t cap, size_t *len)
{
    if (t.kind != IDE_JSON_STRING || !out || !cap) return -1;
    reader r = read_token(p,t);
    size_t n = 0;
    int c;
    while ((c = byte(&r)) >= 0) {
        if (n == cap-1) return -1;
        out[n++] = (char)c;
    }
    out[n] = 0;
    *len = n;
    return 0;
}
/* Bound quadratic duplicate checking independently of caller capacity. */
#define MAX_REPLY_TOKENS 1024u
int ide_ollama_decode(const char *p, size_t n, ide_json_token *t,
    size_t cap, char *content, size_t cc, char *error, size_t ec,
    ide_ollama_reply *out)
{
    size_t count;
    ide_ollama_reply v = {0};
    if (!out) return -1;
    *out = v;
    if (cap > MAX_REPLY_TOKENS) cap = MAX_REPLY_TOKENS;
    if (ide_json_parse(p,n,t,cap,&count) || t[0].kind != IDE_JSON_OBJECT)
        return -1;
    /* Reject duplicate decoded keys in every object, including unknown fields. */
    for (size_t i = 0; i < count; ++i) {
        if (t[i].kind != IDE_JSON_OBJECT) continue;
        for (size_t a = i+1; a < t[i].next; a = t[a+1].next)
            for (size_t b = t[a+1].next; b < t[i].next; b = t[b+1].next)
                if (equal(read_token(p,t[a]),read_token(p,t[b]))) return -1;
    }
    for (size_t i = 1; i < count; i = t[i+1].next) {
        ide_json_token x = t[i+1];
        if (key(p,t[i],"done")) {
            if (x.kind != IDE_JSON_TRUE && x.kind != IDE_JSON_FALSE) return -1;
            v.has_done = 1; v.done = x.kind == IDE_JSON_TRUE;
        } else if (key(p,t[i],"error")) {
            if (decode(p,x,error,ec,&v.error_len)) return -1;
            v.has_error = 1;
        } else if (key(p,t[i],"message")) {
            if (x.kind != IDE_JSON_OBJECT) return -1;
            for (size_t j = i+2; j < x.next; j = t[j+1].next)
                if (key(p,t[j],"content")) {
                    if (decode(p,t[j+1],content,cc,&v.content_len)) return -1;
                    v.has_content = 1;
                }
        }
    }
    if (v.has_error ? (v.has_content || v.has_done) : !v.has_done) return -1;
    *out = v;
    return 0;
}

#include "ollama_tags.h"
#include <stdlib.h>
/* Validate the entire response before emitting any model. */
ide_provider_result ide_ollama_tags_decode(const char *p, size_t n,
    ide_provider_sink sink, void *arg)
{
    ide_json_token *t = malloc(4096u * sizeof *t);
    char name[1024];
    size_t count, array = 0, len;
    ide_provider_result result = IDE_PROVIDER_PROTOCOL;
    if (!t) return IDE_PROVIDER_MEMORY;
    if (!sink) {result=IDE_PROVIDER_INVALID;goto done;}
    if (ide_json_parse(p,n,t,4096,&count) ||
        t[0].kind != IDE_JSON_OBJECT) goto done;
    for (size_t i=0; i<count; ++i) {
        if (t[i].kind != IDE_JSON_OBJECT) continue;
        for (size_t a=i+1; a<t[i].next; a=t[a+1].next)
            for (size_t b=t[a+1].next; b<t[i].next; b=t[b+1].next)
                if (equal(read_token(p,t[a]),read_token(p,t[b]))) goto done;
    }
    for (size_t i=1; i<count; i=t[i+1].next) {
        if (key(p,t[i],"error")) {
            if (t[i+1].kind==IDE_JSON_STRING) result=IDE_PROVIDER_REMOTE;
            goto done;
        }
        if (key(p,t[i],"models")) array=i+1;
    }
    if (!array || t[array].kind != IDE_JSON_ARRAY) goto done;
    for (int pass=0; pass<2; ++pass) {
        for (size_t i=array+1; i<t[array].next; i=t[i].next) {
            size_t field=0;
            if (t[i].kind != IDE_JSON_OBJECT) goto done;
            for (size_t j=i+1; j<t[i].next; j=t[j+1].next)
                if (key(p,t[j],"name")) field=j+1;
            if (!field || decode(p,t[field],name,sizeof name,&len) || !len)
                goto done;
            for (size_t j=0; j<len; ++j)
                if ((unsigned char)name[j]<32 || name[j]==127) goto done;
            if (pass && sink(IDE_PROVIDER_MODEL,(ide_provider_text){name,len},arg)) {
                result=IDE_PROVIDER_SINK;goto done;
            }
        }
    }
    result=IDE_PROVIDER_OK;
done:
    free(t);
    return result;
}
