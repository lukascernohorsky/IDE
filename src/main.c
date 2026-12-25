/* SPDX-License-Identifier: Apache-2.0 */
#include <stdio.h>
#include <string.h>
#include <tcl.h>
#include <tk.h>
#ifdef IDE_ENABLE_AI
#include "ai_bridge.h"
#include "ai_async.h"
#include <http.h>
#endif
int ide_process_register(Tcl_Interp *);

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

    Tcl_FindExecutable(argv[0]);
    Tcl_Interp *interp = Tcl_CreateInterp();
    if (Tcl_Init(interp) != TCL_OK) {
        status = report_error(interp);
        goto done;
    }
    if (!headless && Tk_Init(interp) != TCL_OK) {
        status = report_error(interp);
        goto done;
    }
    if (Tcl_Eval(interp, "namespace eval ::ide {}") != TCL_OK) {
        status = report_error(interp);
        goto done;
    }
    Tcl_CreateObjCommand(interp, "::ide::version", version_command, NULL, NULL);
    if (ide_process_register(interp)!=TCL_OK) {status=report_error(interp); goto done;}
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
        "set ::ide::library {}\n"
        "set d [file dirname [info nameofexecutable]]\n"
        "foreach p [list [file join $d library] "
        "[file join $d .. share ide library]] {\n"
        "  if {[file isfile [file join $p bootstrap.tcl]]} {\n"
        "    set ::ide::library [file normalize $p]; break\n"
        "  }\n"
        "}\n"
        "if {$::ide::library eq {}} {error {IDE runtime library not found}}\n"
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
