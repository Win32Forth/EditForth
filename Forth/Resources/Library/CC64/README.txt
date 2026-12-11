CC64 on EditForth
=================

Philip Zembrod's cc64, a Small-C compiler, retargeted so it runs inside
EditForth and emits colon definitions. The original compiler targets the
6502 on a C64, C16, Plus/4, or Commander X16. This copy does not include
the VICE emulator, VolksForth, or the 6502 code generator.

License
-------
The compiler is Copyright (c) 1989-2021 Philip Zembrod, BSD 3-clause
(no endorsement). It contains VolksForth parts under the BSD 2-clause
license. See COPYING. EditForth itself is public domain. These terms
apply to the files in this folder.

Load
----
  FROMLIB FLOAD CC64/CC64.FTH
  FROMLIB S" CC64/c/samples/hello-host.c" CC64-TO-FILE

FROMLIB reads the app bundle. Until the next EditForth build, INCLUDE
the project copy or ~/Documents/EditForth/Library/CC64 by an absolute
path. CC64-TO-FILE writes the sibling .fth and does not INCLUDE it.
A path that starts with Library/, and a relative path while FROMLIB is
armed, are resolved with LIBRARY-PATH. On an installed copy that is
Documents/EditForth/Library. An absolute path is used as given.

Words:
  CC64          ( ina inu outa outu -- )   compile one file to one file
  CC64-TO-FILE  ( a u -- )                 write the sibling .fth
  CC64-FILE     ( "path" -- )              parse a path and write the sibling .fth
  CC64-E2E      ( a u -- )                 prepend test-setup.h, compile, INCLUDE
  CC64-INCDIR   ( a u -- )                 extra #include directory, with a trailing /

The generated file begins with ANEW CC64_USER_MODULE and loads the
runtime with FROMLIB S" CC64/CC64-RT.FTH" INCLUDED. The emitter breaks
lines at IF, ELSE, THEN, BEGIN, WHILE, REPEAT, and UNTIL, and indents
the words those control words enclose. A program's main
is CF-MAIN. Call it and DROP the cell it
leaves. Names are folded to uppercase, so a C function itoa becomes
CF-ITOA and a global count becomes CG-COUNT. Two C names that differ
only by case become one Forth word. String bytes keep their original case.

Language
--------
See doc/C-lang-subset.md. Signed 16-bit int, unsigned 8-bit char, one
pointer level, one array dimension. No struct, union, typedef, enum,
cast, goto, float, long, or void. #define stores a constant. It is not
a macro. #include nests four files deep. #pragma cc64 is ignored.
extern, _fastcall, const, signed, volatile, auto, and register are
accepted. An absolute address written with *= is parsed and ignored.
K&R and ANSI declarations both work.

sizeof reports the 6502 sizes: char 1, int 2, pointer 2. The host cell
is wider. Arithmetic wraps to 16 bits. A pointer kept in an int is
truncated with C16. Keep a function address in a pointer.

Division and remainder are floored, matching the cc64 tests. A negative
left shift and a negative right shift follow those tests.

Tests
-----
c/tests/e2e holds one C file and a .golden file for each program.
CC64-E2E prepends c/include/test-setup.h, compiles, and INCLUDEs the
Forth. Then run CF-ADD_TEST, CF-SHIFT_TEST, CF-DIV_TEST, CF-MOD_TEST,
CF-MULT_TEST, CF-SUB_TEST, CF-FOR_TEST, CF-WHILE_TEST, CF-DO_TEST,
CF-SWITCH_TEST, CF-PARTIALFOR_TEST, CF-COMPOUND_TEST, CF-ITOA_TEST,
CF-HELLOWORLD_TEST, or CF-HELLOWORLD3_TEST, and DROP the leftover cell.
CC64-E2E always writes /tmp/cc64-e2e.c and /tmp/cc64-e2e.fth, so run
one compile at a time.

forward-test prints

  forward 1
  forward 2

and then reports that the final-address assert failed. Both addresses
are the same deferred word. An int keeps 16 bits of that word, so the
two address-order asserts do not describe a 6502 layout. The printed
lines are the check that matters.

Samples
-------
c/samples/hello-host.c prints hi and a newline.
helloworld-c64.c prints hello, world! four times.
sieve-c64.c counts odd primes with MAX 8191 and prints 1899 primes.
vccc2023-c64.c prints a star pattern.
kernal-io-c64.c and kernal-io-c16.c compile as ordinary words. The
*= Kernal addresses are not called.

Library sources
---------------
c/lib holds the C sources for abs, atoi, and the string and memory
functions. c/lib/stdlib/atoi-host.c includes ctype.h, string.h, and
atoi.c so the C function can replace CF-ATOI. The C strncpy pads with
while (n-- > 1), which is the cc64 source as shipped. CC64-RT.FTH has
its own strncpy, used until a compiled C definition replaces it.

Runtime
-------
CC64-RT.FTH is the console runtime. ctype is ASCII. putchar writes the
console. fopen, fclose, fgetc, fgets, and remove return 0. getchar
returns 0, so a program that waits for a key does not block the agent.
doc/Lib-reference.md describes the original cc64 library, including
PETSCII ctype and CBM file calls.
