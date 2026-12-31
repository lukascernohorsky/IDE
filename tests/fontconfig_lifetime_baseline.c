/* SPDX-License-Identifier: Apache-2.0 */
/* Standalone Fontconfig control: no Tcl, Tk or IDE code is linked. */
#include <stdio.h>
#include <string.h>
#include <fontconfig/fontconfig.h>

int main(int argc, char **argv)
{
    if (argc != 2 || (strcmp(argv[1], "init") && strcmp(argv[1], "fini"))) {
        fputs("Usage: fontconfig-control init|fini\n", stderr);
        return 2;
    }
    if (!FcInit()) {
        fputs("Fontconfig initialization failed\n", stderr);
        return 1;
    }
    printf("FONTCONFIG_VERSION %d\n", FcGetVersion());
    if (!strcmp(argv[1], "fini")) {
        puts("FONTCONFIG_BASELINE_BEFORE_FC_FINI");
        if (fflush(stdout) != 0) return 1;
        FcFini();
        puts("FONTCONFIG_BASELINE_AFTER_FC_FINI");
    }
    printf("FONTCONFIG_BASELINE_COMPLETE %s\n", argv[1]);
    return fflush(stdout) == 0 ? 0 : 1;
}
