# Same-directory save staging / ukládání ve stejném adresáři

IDE Extended CI #4 failed one Windows GUI test (gui-events-174) in
the setup while creating a temporary file for an ordinary document
save. The installed Windows Tcl 8.6.18 implementation of file tempfile
uses GetTempPathW rather than the specified destination directory.
The precise reason for the observed EACCES within that environment
is not established.

The shared save helper exclusively creates a uniquely named file
beside its destination, with mode 0600 where supported. Only EEXIST
allows a bounded retry; permission, I/O and missing-directory errors
propagate immediately. All six existing document, AI settings,
recovery, designer and export staging paths use the same helper.
Existing stale-document, rename, cleanup and overwrite checks remain.
This does not claim stronger crash atomicity than the platform's
existing replacement implementation.

The native Linux Tcl 8.6.16 build passed 159 core cases including a
100 MiB document, 147 designer cases, 15 recovery cases and 13 AI
settings cases. New regression fixtures verify real same-directory
placement, collision ownership, cleanup, and a single failed
permission attempt without changing existing contents. Windows
native and graphical qualification still requires an actual CI run.

**Česky:** Windows CI selhalo při vytvoření dočasného souboru ve
stávající cestě ukládání. Sdílený helper nyní vytvoří soubor skutečně
vedle cílového, výhradně a bez přepisování kolidujícího názvu.
Opakuje pouze kolizi názvu, nikoli EACCES. Zachová kontrolu zastaralého
dokumentu a dosavadní pravidla výměny souboru. Lokálně prošlo 334
souvisejících testů, včetně 100 MiB. Skutečné Windows ověření zbývá.
