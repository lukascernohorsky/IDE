/* SPDX-License-Identifier: Apache-2.0 */
#if !defined(_WIN32) && !defined(_POSIX_C_SOURCE)
#define _POSIX_C_SOURCE 200809L
#endif
#include <stdio.h>
#include <stdlib.h>
#include <locale.h>
#include <string.h>
#include <tcl.h>
#include <tk.h>
#ifdef IDE_ENABLE_AI
#include "ai_bridge.h"
#include "ai_async.h"
#include <http.h>
#endif
int ide_process_register(Tcl_Interp *);
int ide_fs_create_register(Tcl_Interp *);
int ide_designer_json_register(Tcl_Interp *);

#if TCL_MAJOR_VERSION < 8 || (TCL_MAJOR_VERSION == 8 && TCL_MINOR_VERSION < 6)
#error "IDE requires Tcl 8.6 or newer"
#endif
#if TK_MAJOR_VERSION < 8 || (TK_MAJOR_VERSION == 8 && TK_MINOR_VERSION < 6)
#error "IDE requires Tk 8.6 or newer"
#endif
#if TCL_MAJOR_VERSION != TK_MAJOR_VERSION || TCL_MINOR_VERSION != TK_MINOR_VERSION
#error "Tcl and Tk headers must target the same major/minor release"
#endif

static int version_command(ClientData data, Tcl_Interp *interp, int objc,
                           Tcl_Obj *const objv[])
{
    (void)data;
    if (objc != 1) {
        Tcl_WrongNumArgs(interp, 1, objv, "");
        return TCL_ERROR;
    }
    Tcl_SetObjResult(interp, Tcl_NewStringObj(IDE_VERSION, -1));
    return TCL_OK;
}

static int report_error(Tcl_Interp *interp)
{
    const char *details = Tcl_GetVar(interp, "errorInfo", TCL_GLOBAL_ONLY);
    fprintf(stderr, "%s\n", details ? details : Tcl_GetStringResult(interp));
    return 1;
}

#ifndef _WIN32
/* Locale spellings differ across BSD, Linux and macOS. Probe only CTYPE
 * before Tcl startup, then restore the process's original CTYPE. If none
 * is installed, retain native Tcl's locale choice and verify its actual
 * encoding before exposing any filesystem editing commands. */
static int utf8_locale_hint(const char **hint)
{
    static const char *const candidates[]={
        "C.UTF-8", "C.utf8", "C.UTF8",
        "en_US.UTF-8", "en_US.utf8", "en_US.UTF8", "UTF-8", NULL
    };
    *hint=NULL;
    const char *current=setlocale(LC_CTYPE,NULL);
    if(!current) return 1;
    size_t n=strlen(current)+1;
    char *saved=malloc(n);
    if(!saved) return 1;
    memcpy(saved,current,n);
    const char *selected=NULL;
    for(size_t i=0;candidates[i];++i) {
        if(setlocale(LC_CTYPE,candidates[i])) {
            selected=candidates[i];
            break;
        }
    }
    int restored=setlocale(LC_CTYPE,saved)!=NULL;
    free(saved);
    if(!restored) return 1;
    *hint=selected;
    return 0;
}
#endif

/* Tcl 8.6 chooses a lossy Latin-1 encoding for a POSIX C locale.
 * Unix filenames are byte strings, and IDE's source/document paths use
 * UTF-8. Choose UTF-8 for the unqualified portable locale only; an explicit
 * other locale and the native Windows path encoding remain Tcl's choice.
 * Set the temporary locale before Tcl_FindExecutable so its cached path
 * is decoded correctly even when the executable's own directory is UTF-8.
 * Tcl 9 may defer system encoding initialization until Tcl_CreateInterp /
 * Tcl_Init. Keep the temporary hint through that initialization, then restore
 * both the actual process environment and Tcl's env array before exposing
 * the IDE, loading Tk, or executing a user script.
 */
static int find_executable(const char *argv0, int *utf8_fallback,
                           int *locale_hint_active, const char **restore_all)
{
    *utf8_fallback=0;
    *locale_hint_active=0;
    *restore_all=NULL;
#ifndef _WIN32
    const char *all=getenv("LC_ALL");
    const char *locale=all;
    if(!locale || !*locale) locale=getenv("LC_CTYPE");
    if(!locale || !*locale) locale=getenv("LANG");
    if(!locale || !*locale || strcmp(locale,"C")==0 || strcmp(locale,"POSIX")==0) {
        /* Only these literal originals are possible on the fallback path;
         * getenv's pointer may be invalidated by setenv. */
        const char *restore=all ? (*all ? (strcmp(all,"C")==0 ? "C" : "POSIX") : "") : NULL;
        const char *hint;
        if(utf8_locale_hint(&hint)) {
            fprintf(stderr, "Cannot determine a UTF-8 path encoding safely.\n");
            return 1;
        }
        *utf8_fallback=1;
        if(!hint) {
            /* Some platforms already use UTF-8 independent of libc's
             * locale availability. Do not invent an unavailable locale. */
            Tcl_FindExecutable(argv0);
            return 0;
        }
        if(setenv("LC_ALL",hint,1)!=0) {
            perror("Cannot initialize UTF-8 path encoding");
            return 1;
        }
        *restore_all=restore;
        *locale_hint_active=1;
        Tcl_FindExecutable(argv0);
        return 0;
    }
#endif
    Tcl_FindExecutable(argv0);
    return 0;
}

static int restore_inherited_locale(Tcl_Interp *interp, const char *restore)
{
#ifndef _WIN32
    /* Tcl_Init can have populated env while LC_ALL held the temporary hint.
     * Restore through libc: some Tcl 8.6 builds change environ directly,
     * leaving FreeBSD libc's getenv bookkeeping stale. Then explicitly
     * resynchronize the whole traced Tcl env array with native environ.
     * An element unset after libc unsetenv would instead read a stale entry.
     * Array operations invoke Tcl's environment synchronization trace.
     * Keep absent distinct from present-but-empty. */
    if((restore ? setenv("LC_ALL",restore,1) : unsetenv("LC_ALL"))!=0) {
        perror("Cannot restore inherited LC_ALL");
        return 1;
    }
    if(Tcl_EvalEx(interp,"array names ::env LC_ALL",-1,TCL_EVAL_GLOBAL)!=TCL_OK)
        return report_error(interp);
    const char *names=Tcl_GetStringResult(interp);
    int array_matches=restore ? strcmp(names,"LC_ALL")==0 : *names=='\0';
    const char *value=restore ? Tcl_GetVar2(interp,"env","LC_ALL",TCL_GLOBAL_ONLY) : NULL;
    const char *actual=getenv("LC_ALL");
    if(!array_matches ||
       (restore && (!actual || strcmp(actual,restore)!=0 || !value || strcmp(value,restore)!=0)) ||
       (!restore && actual)) {
        fprintf(stderr,"Cannot restore inherited LC_ALL exactly.\n");
        return 1;
    }
    Tcl_ResetResult(interp);
#else
    (void)interp; (void)restore;
#endif
    return 0;
}

int main(int argc, char **argv)
{
    int headless = 0;
    int status = 0;
#ifdef IDE_ENABLE_AI
    int http_ready = 0;
#endif
    const char *script = NULL;
    for (int i = 1; i < argc; ++i) {
        if (strcmp(argv[i], "--headless") == 0) {
            headless = 1;
        } else if (strcmp(argv[i], "--script") == 0 && i + 1 < argc) {
            script = argv[++i];
        } else if (strcmp(argv[i], "--version") == 0) {
            puts(IDE_VERSION);
            return 0;
        } else {
            fprintf(stderr, "Usage: ide [--headless] [--script path] [--version]\n");
            return 2;
        }
    }

    int utf8_fallback=0, locale_hint_active=0;
    const char *restore_all=NULL;
    if(find_executable(argv[0],&utf8_fallback,&locale_hint_active,&restore_all)) return 1;
    Tcl_Interp *interp = Tcl_CreateInterp();
    if (Tcl_Init(interp) != TCL_OK) {
        status = report_error(interp);
        goto done;
    }
    if(locale_hint_active && restore_inherited_locale(interp,restore_all)) {
        status=1;
        goto done;
    }
    if (utf8_fallback && strcmp(Tcl_GetEncodingName(NULL), "utf-8") != 0) {
        fprintf(stderr, "C/POSIX locale requires UTF-8 filesystem encoding; use a UTF-8 locale.\n");
        status = 1;
        goto done;
    }
    if (Tcl_Eval(interp, "namespace eval ::ide {}") != TCL_OK) {
        status = report_error(interp);
        goto done;
    }
    /* Resolve the same trusted bundled/installed runtime before Tk so
       Xcursor preferences can be supplied before Tk opens its display.
       Headless startup resolves its ordinary core library but never loads
       the appearance package. */
    if (Tcl_Eval(interp,
        "set ::ide::library {}\n"
        "set d [file dirname [info nameofexecutable]]\n"
        "foreach p [list [file join $d library] "
        "[file join $d .. share ide library]] {\n"
        "  if {[file isfile [file join $p bootstrap.tcl]]} {\n"
        "    set ::ide::library [file normalize $p]; break\n"
        "  }\n"
        "}\n"
        "if {$::ide::library eq {}} {error {IDE runtime library not found}}\n"
        ) != TCL_OK) {
        status = report_error(interp);
        goto done;
    }
    if (!headless) {
        if (Tcl_Eval(interp,
            "source -encoding utf-8 [file join $::ide::library nativeui cursor.tcl]\n"
            "::nativeui::cursor::preflight"
            ) != TCL_OK || Tk_Init(interp) != TCL_OK ||
            Tcl_Eval(interp, "::nativeui::cursor::initWindows") != TCL_OK) {
            status = report_error(interp);
            goto done;
        }
    }
    Tcl_CreateObjCommand(interp, "::ide::version", version_command, NULL, NULL);
    if (ide_process_register(interp)!=TCL_OK) {status=report_error(interp); goto done;}
    if (ide_fs_create_register(interp)!=TCL_OK) {status=report_error(interp); goto done;}
    if (ide_designer_json_register(interp)!=TCL_OK) {status=report_error(interp); goto done;}
#ifdef IDE_ENABLE_AI
    if (ide_http_init()!=0) { status=1; goto done; }
    http_ready=1;
    if (ide_ai_register(interp)!=TCL_OK || ide_ai_async_register(interp)!=TCL_OK) { status=report_error(interp); goto done; }
    Tcl_SetVar(interp, "::ide::ai_enabled", "1", TCL_GLOBAL_ONLY);
#else
    Tcl_SetVar(interp, "::ide::ai_enabled", "0", TCL_GLOBAL_ONLY);
#endif
    Tcl_SetVar(interp, "::ide::headless", headless ? "1" : "0", TCL_GLOBAL_ONLY);
    if (Tcl_Eval(interp,
        "source -encoding utf-8 [file join $::ide::library bootstrap.tcl]\n"
        ) != TCL_OK) {
        status = report_error(interp);
        goto done;
    }
    if (script) {
        Tcl_Obj *path = Tcl_NewStringObj(script, -1);
        Tcl_IncrRefCount(path);
        int result = Tcl_FSEvalFileEx(interp, path, "utf-8");
        Tcl_DecrRefCount(path);
        if (result != TCL_OK) {
            status = report_error(interp);
            goto done;
        }
    }
    if (!headless) {
        Tk_MainLoop();
    }
done:
    Tcl_DeleteInterp(interp);
#ifdef IDE_ENABLE_AI
    if (http_ready) ide_http_cleanup();
#endif
    Tcl_Finalize();
    return status;
}
