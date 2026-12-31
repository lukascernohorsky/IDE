/* SPDX-License-Identifier: Apache-2.0 */
/* Standalone Tcl/Tk lifetime control. No IDE code or scripts are linked. */
#include <stdio.h>
#include <string.h>
#include <tcl.h>
#include <tk.h>
#ifdef TK_BASELINE_FONTCONFIG_FINI
#include <fontconfig/fontconfig.h>
#endif

int main(int argc, char **argv)
{
    const char *mode;
    int status = 1;
    Tcl_Interp *interp;
    if (argc != 2 || (strcmp(argv[1], "headless") &&
        strcmp(argv[1], "bare") && strcmp(argv[1], "widgets"))) {
        fputs("Usage: tk-lifetime-baseline headless|bare|widgets\n", stderr);
        return 2;
    }
    mode = argv[1];
    Tcl_FindExecutable(argv[0]);
    interp = Tcl_CreateInterp();
    if (Tcl_Init(interp) != TCL_OK) goto done;
    if (strcmp(mode, "headless")) {
        if (Tk_Init(interp) != TCL_OK) goto done;
        if (!strcmp(mode, "widgets") && Tcl_Eval(interp,
            "ttk::label .label -text {Ordinary label}\n"
            "ttk::entry .entry\n"
            "text .text -width 30 -height 3\n"
            "ttk::treeview .tree -height 2\n"
            "listbox .list -height 2\n"
            "pack .label .entry .text .tree .list\n"
            ".text insert end {Ordinary editor text}\n"
            ".tree insert {} end -text {Example row}\n"
            ".list insert end {Example row}\n"
            "foreach f {TkDefaultFont TkTextFont TkFixedFont TkHeadingFont} {\n"
            "  if {[font measure $f {Example text}] <= 0} {error {Font measure failed}}\n"
            "}\n") != TCL_OK) goto done;
        if (Tcl_Eval(interp, "update; destroy .; update idletasks") != TCL_OK)
            goto done;
    }
    status = 0;
done:
    if (status) fprintf(stderr, "%s\n", Tcl_GetStringResult(interp));
    Tcl_DeleteInterp(interp);
    Tcl_Finalize();
#ifdef TK_BASELINE_FONTCONFIG_FINI
    /* Standalone control only. Do not call this from production IDE or
     * while any toolkits/clients could still use Fontconfig. */
    if (!status && !strcmp(mode, "widgets")) {
        puts("TK_LIFETIME_BASELINE_BEFORE_FC_FINI");
        if (fflush(stdout) != 0) return 1;
        FcFini();
        puts("TK_LIFETIME_BASELINE_AFTER_FC_FINI");
    }
#endif
    if (!status) {
        printf("TK_LIFETIME_BASELINE_COMPLETE %s\n", mode);
        if (fflush(stdout) != 0) status = 1;
    }
    return status;
}
