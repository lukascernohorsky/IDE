/* SPDX-License-Identifier: Apache-2.0 */
/* Linked only into the disposable Linux Tcl/Tk 9 AI-off comparison.
 * The production executable and ordinary defensive build do not use this. */
#include <stdio.h>
#include <string.h>
#include <fontconfig/fontconfig.h>

int __real_main(int argc, char **argv);
void __real_Tcl_Finalize(void);
static unsigned finalized;

void __wrap_Tcl_Finalize(void)
{
    __real_Tcl_Finalize();
    ++finalized;
}

static int selected_gui_test(int argc, char **argv)
{
    return argc == 3 && !strcmp(argv[1], "--script") &&
        (!strcmp(argv[2], "tests/gui-events.test") ||
         !strcmp(argv[2], "tests/designer-ui.test") ||
         !strcmp(argv[2], "tests/gui-vcs.test"));
}

int __wrap_main(int argc, char **argv)
{
    const int selected = selected_gui_test(argc, argv);
    const int rc = __real_main(argc, argv);
    if (!selected || rc != 0) return rc;
    /* Require the actual IDE main to return after exactly one normal
     * Tcl_Finalize. A Tcl script that exits early cannot pass this gate. */
    if (finalized != 1) {
        fputs("IDE_FONTCONFIG_DIAGNOSTIC_FINALIZE_MISSING\n", stderr);
        return 1;
    }
    fputs("IDE_FONTCONFIG_DIAGNOSTIC_BEFORE_FC_FINI\n", stderr);
    if (fflush(stderr) != 0) return 1;
    FcFini();
    fputs("IDE_FONTCONFIG_DIAGNOSTIC_AFTER_FC_FINI\n", stderr);
    return fflush(stderr) != 0 ? 1 : 0;
}
