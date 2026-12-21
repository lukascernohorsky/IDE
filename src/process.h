/* SPDX-License-Identifier: Apache-2.0 */
#ifndef IDE_PROCESS_H
#define IDE_PROCESS_H
#include <stddef.h>

typedef struct ide_process ide_process;
typedef enum { IDE_PROCESS_BATCH, IDE_PROCESS_PIPE, IDE_PROCESS_TERMINAL } ide_process_mode;
typedef enum { IDE_PROCESS_RUNNING, IDE_PROCESS_EXIT, IDE_PROCESS_SIGNAL, IDE_PROCESS_ERROR } ide_process_kind;
typedef struct { ide_process_kind kind; unsigned long code; } ide_process_result;

/* The caller owns the zero-terminated UTF-8 argument vector until start
 * returns. No shell, no cwd mutation in the parent, no implicit input. */
int ide_process_start(ide_process **out, const char *const *argv, const char *cwd,
                      ide_process_mode mode, int columns, int rows);
/* Nonblocking, byte-oriented. 0 means no progress; -1 means I/O error. */
int ide_process_read(ide_process *p, unsigned char *buf, size_t size);
int ide_process_write(ide_process *p, const unsigned char *buf, size_t size);
int ide_process_close_input(ide_process *p);
int ide_process_resize(ide_process *p, int columns, int rows);
int ide_process_stop(ide_process *p, int force);
ide_process_result ide_process_status(ide_process *p);
void ide_process_destroy(ide_process *p);
#endif
