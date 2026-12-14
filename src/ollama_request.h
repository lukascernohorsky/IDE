/* SPDX-License-Identifier: Apache-2.0 */
#ifndef IDE_OLLAMA_REQUEST_H
#define IDE_OLLAMA_REQUEST_H
#include <stddef.h>
typedef struct { const char *data; size_t len; } ide_ollama_text;
typedef enum { IDE_OLLAMA_SYSTEM, IDE_OLLAMA_USER, IDE_OLLAMA_ASSISTANT } ide_ollama_role;
typedef struct { ide_ollama_role role; ide_ollama_text content; } ide_ollama_message;
/* Disjoint caller-owned input/output. Length excludes NUL. On failure
 * length is zero and output must be discarded. Maximum JSON size 1 MiB. */
int ide_ollama_request(ide_ollama_text, const ide_ollama_message *, size_t,
    int, char *, size_t, size_t *);
#endif
