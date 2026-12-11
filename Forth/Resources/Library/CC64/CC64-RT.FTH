\ CC64-RT.FTH  — 16-bit C runtime for the EditForth cc64 compiler.
\ The generated program INCLUDEs this file. No CODE words.
\ cc64 ints are signed 16-bit. Division and remainder match the
\ cc64 tests (floored), which is not EditForth's toward-zero / and MOD.
\ Char is unsigned 8-bit. Pointers are host addresses.
\ The Forth libc below is a host implementation of the same names.
\ A compiled C definition does  IS CF-NAME  and replaces that body.
\ Scratch variables in the libc are not reentrant.

ONLY FORTH ALSO DEFINITIONS DECIMAL

\ ---------- 16-bit arithmetic ----------

: C16 ( n -- n16 )
    $FFFF AND  DUP $8000 AND IF 65536 - THEN ;

: C8 ( n -- n8 )  $FF AND ;

: C+ ( a b -- n )  + C16 ;
: C- ( a b -- n )  - C16 ;
: C* ( a b -- n )  * C16 ;
: CNEG ( n -- n )  NEGATE C16 ;
: CINV ( n -- n )  INVERT C16 ;
: CAND ( a b -- n )  AND C16 ;
: COR ( a b -- n )  OR C16 ;
: CXOR ( a b -- n )  XOR C16 ;
: CNOT ( n -- n )  0= IF 1 ELSE 0 THEN ;
: CBOOL ( n -- n )  0= IF 0 ELSE 1 THEN ;

\ Signs differ and the symmetric remainder is nonzero: step the
\ toward-zero quotient down so the remainder takes the divisor's sign.
: C/ ( n d -- q )
    2DUP XOR 0< >R
    2DUP MOD >R
    / R> R>
    SWAP 0<> AND IF 1- THEN
    C16 ;

: CMOD ( n d -- r )  2DUP C/ * - C16 ;

: CSHL ( n c -- n )
    DUP 0> IF 63 AND LSHIFT ELSE DROP THEN C16 ;

: CSHR ( n c -- n )
    DUP 0> IF
        31 MIN 0 DO 2/ LOOP
    ELSE
        DROP
    THEN
    C16 ;

: CEQ ( a b -- n )  = IF 1 ELSE 0 THEN ;
: CNE ( a b -- n )  = IF 0 ELSE 1 THEN ;
: CLT ( a b -- n )  < IF 1 ELSE 0 THEN ;
: CGT ( a b -- n )  > IF 1 ELSE 0 THEN ;
: CLE ( a b -- n )  > IF 0 ELSE 1 THEN ;
: CGE ( a b -- n )  < IF 0 ELSE 1 THEN ;

\ ---------- call frames ----------
\ Header: old-fp, old byte-pointer, return-flag, return-value.
\ Then 64 local slots. Slots 32..39 break, 40..47 continue, 48..55 switch.

8192 CONSTANT CMEMN
CREATE CMEM CMEMN CELLS ALLOT
VARIABLE CSP
VARIABLE CFP
VARIABLE CBP
CREATE CBYTES 65536 ALLOT

: CIX ( i -- addr )  CELLS CMEM + ;

: CFRAME0 ( -- )  0 CSP !  0 CFP !  0 CBP ! ;

: CFRAME ( n -- )
    CFP @ CSP @ CIX !
    CBP @ CSP @ 1+ CIX !
    0 CSP @ 2 + CIX !
    0 CSP @ 3 + CIX !
    CSP @ 4 + CFP !
    CFP @ + CSP !
    CFP @ CIX  CSP @ CFP @ - CELLS ERASE ;

: CUNFRAME ( -- )
    CFP @ 4 -
    DUP CIX @ CFP !
    DUP 1+ CIX @ CBP !
    CSP ! ;

: CSLOTA ( slot -- addr )  CELLS CFP @ CELLS + CMEM + ;
: CSLOT@ ( slot -- n )  CSLOTA @ ;
: CSLOT! ( n slot -- )  CSLOTA ! ;

: CRET?! ( n -- )  CFP @ 2 - CIX ! ;
: CRET?@ ( -- n )  CFP @ 2 - CIX @ ;
: CRET! ( n -- )  CFP @ 1- CIX ! ;
: CRET@ ( -- n )  CFP @ 1- CIX @ ;

: CLB! ( n d -- )  32 + CSLOT! ;
: CLB@ ( d -- n )  32 + CSLOT@ ;
: CLC! ( n d -- )  40 + CSLOT! ;
: CLC@ ( d -- n )  40 + CSLOT@ ;
: CSW! ( n d -- )  48 + CSLOT! ;
: CSW@ ( d -- n )  48 + CSLOT@ ;

: CALLOC ( n -- addr )
    CBP @ SWAP
    2DUP + CBP !
    OVER SWAP ERASE ;

CFRAME0

\ ---------- console ----------

: (PUTC) ( c -- c )
    C8 DUP 10 = IF DROP CR 10 ELSE
        DUP 13 = IF DROP CR 13 ELSE DUP EMIT THEN THEN ;

DEFER CF-PUTC
' (PUTC) IS CF-PUTC
DEFER CF-PUTCHAR
' (PUTC) IS CF-PUTCHAR

: (NOCONST) ( n -- n )  C16 ;
DEFER CF-NOCONST
' (NOCONST) IS CF-NOCONST

: (OPEN4) ( lfn fa sa name -- n )  2DROP 2DROP 0 ;
DEFER CF-_OPEN
' (OPEN4) IS CF-_OPEN

: (DROP0) ( n -- n )  DROP 0 ;
DEFER CF-_CLOSE
' (DROP0) IS CF-_CLOSE
DEFER CF-_CHKOUT
' (DROP0) IS CF-_CHKOUT
DEFER CF-__CHKOUT
' (DROP0) IS CF-__CHKOUT
DEFER CF-__CHKIN
' (DROP0) IS CF-__CHKIN
DEFER CF-_READST
' (DROP0) IS CF-_READST

: (ZERO) ( -- n )  0 ;
DEFER CF-_CLRCHN
' (ZERO) IS CF-_CLRCHN
DEFER CF-_CLALL
' (ZERO) IS CF-_CLALL
DEFER CF-__OPEN
' (ZERO) IS CF-__OPEN
DEFER CF-_UNLSN
' (ZERO) IS CF-_UNLSN
DEFER CF-_UNTLK
' (ZERO) IS CF-_UNTLK

: (KEY0) ( -- n )  0 ;
DEFER CF-_CHRIN
' (KEY0) IS CF-_CHRIN
DEFER CF-_GETIN
' (KEY0) IS CF-_GETIN
DEFER CF-_ACPTR
' (KEY0) IS CF-_ACPTR
DEFER CF-GETCHAR
' (KEY0) IS CF-GETCHAR

\ fastcall stubs that ignore one argument and return 0
DEFER CF-_CHROUT
' (DROP0) IS CF-_CHROUT
DEFER CF-_CIOUT
' (DROP0) IS CF-_CIOUT
DEFER CF-_LISTEN
' (DROP0) IS CF-_LISTEN
DEFER CF-_SECOND
' (DROP0) IS CF-_SECOND
DEFER CF-_TALK
' (DROP0) IS CF-_TALK
DEFER CF-_TKSA
' (DROP0) IS CF-_TKSA

\ ---------- ctype (ASCII, not PETSCII) ----------

: (ISSPACE) ( c -- n )
    C8 DUP 32 = IF DROP 1 ELSE
        DUP 8 > OVER 14 < AND IF DROP 1 ELSE DROP 0 THEN
    THEN ;
DEFER CF-ISSPACE
' (ISSPACE) IS CF-ISSPACE

: (ISDIGIT) ( c -- n )
    C8 DUP 48 >= OVER 57 <= AND IF DROP 1 ELSE DROP 0 THEN ;
DEFER CF-ISDIGIT
' (ISDIGIT) IS CF-ISDIGIT

: (ISUPPER) ( c -- n )
    C8 DUP 65 >= OVER 90 <= AND IF DROP 1 ELSE DROP 0 THEN ;
DEFER CF-ISUPPER
' (ISUPPER) IS CF-ISUPPER

: (ISLOWER) ( c -- n )
    C8 DUP 97 >= OVER 122 <= AND IF DROP 1 ELSE DROP 0 THEN ;
DEFER CF-ISLOWER
' (ISLOWER) IS CF-ISLOWER

: (ISALPHA) ( c -- n )
    DUP CF-ISUPPER  SWAP CF-ISLOWER  OR CBOOL ;
DEFER CF-ISALPHA
' (ISALPHA) IS CF-ISALPHA

: (ISALNUM) ( c -- n )
    DUP CF-ISALPHA  SWAP CF-ISDIGIT  OR CBOOL ;
DEFER CF-ISALNUM
' (ISALNUM) IS CF-ISALNUM

: (TOLOWER) ( c -- c )
    C8 DUP 65 >= OVER 90 <= AND IF 32 + THEN ;
DEFER CF-TOLOWER
' (TOLOWER) IS CF-TOLOWER

: (TOUPPER) ( c -- c )
    C8 DUP 97 >= OVER 122 <= AND IF 32 - THEN ;
DEFER CF-TOUPPER
' (TOUPPER) IS CF-TOUPPER

\ ---------- memory and strings ----------
\ Scratch cells. Not safe if one of these words calls another that uses the same cell.

VARIABLE Z1
VARIABLE Z2
VARIABLE Z3
VARIABLE Z4

: (STRLEN) ( a -- n )
    0 BEGIN OVER C@ WHILE 1+ SWAP 1+ SWAP REPEAT NIP ;
DEFER CF-STRLEN
' (STRLEN) IS CF-STRLEN

: (STRCMP) ( a b -- n )
    BEGIN
        OVER C@ OVER C@ = OVER C@ AND
    WHILE
        1+ SWAP 1+ SWAP
    REPEAT
    C@ SWAP C@ SWAP - C16 ;
DEFER CF-STRCMP
' (STRCMP) IS CF-STRCMP

: (STRCPY) ( d s -- d )
    OVER Z1 !
    BEGIN
        DUP C@ OVER C!
        DUP C@
    WHILE
        1+ SWAP 1+ SWAP
    REPEAT
    2DROP Z1 @ ;
DEFER CF-STRCPY
' (STRCPY) IS CF-STRCPY

: (MEMCHR) ( s c n -- a )
    Z3 ! Z2 ! Z1 !
    0 Z4 !
    BEGIN Z3 @ 0> Z4 @ 0= AND WHILE
        Z1 @ C@ Z2 @ C8 = IF
            Z1 @ Z4 !
        ELSE
            1 Z1 +!
            -1 Z3 +!
        THEN
    REPEAT
    Z4 @ ;
DEFER CF-MEMCHR
' (MEMCHR) IS CF-MEMCHR

: (MEMCMP) ( s1 s2 n -- n )
    Z3 ! Z2 ! Z1 !
    0
    BEGIN DUP 0= Z3 @ 0> AND WHILE
        DROP
        Z1 @ C@ Z2 @ C@ - DUP IF
            C16
            0 Z3 !
        ELSE
            DROP
            1 Z1 +!  1 Z2 +!  -1 Z3 +!
            0
        THEN
    REPEAT ;
DEFER CF-MEMCMP
' (MEMCMP) IS CF-MEMCMP

: (MEMCPY) ( d s n -- d )
    ROT DUP Z4 !
    SWAP Z1 ! Z2 !
    DUP 0> IF
        0 DO
            Z1 @ C@ Z2 @ C!
            1 Z1 +!  1 Z2 +!
        LOOP
    ELSE DROP THEN
    Z4 @ ;
DEFER CF-MEMCPY
' (MEMCPY) IS CF-MEMCPY

: (MEMSET) ( s c n -- s )
    ROT DUP Z4 !
    SWAP Z2 ! Z1 !
    DUP 0> IF
        0 DO Z1 @ C8 Z2 @ C!  1 Z2 +! LOOP
    ELSE DROP THEN
    Z4 @ ;
DEFER CF-MEMSET
' (MEMSET) IS CF-MEMSET

\ dest <= src copies forward, otherwise backward, so overlap is safe.
: (MEMMOVE) ( d s n -- d )
    ROT DUP Z4 !
    SWAP Z1 ! Z2 !
    DUP 0> IF
        Z2 @ Z1 @ <= IF
            0 DO
                Z1 @ C@ Z2 @ C!
                1 Z1 +!  1 Z2 +!
            LOOP
        ELSE
            DUP Z1 +!  DUP Z2 +!
            0 DO
                -1 Z1 +!  -1 Z2 +!
                Z1 @ C@ Z2 @ C!
            LOOP
        THEN
    ELSE DROP THEN
    Z4 @ ;
DEFER CF-MEMMOVE
' (MEMMOVE) IS CF-MEMMOVE

: (STRCHR) ( s c -- a )
    Z2 ! Z1 !
    BEGIN Z1 @ C@ DUP WHILE
        Z2 @ C8 = IF Z1 @ Z4 !  0 Z1 ! ELSE
            1 Z1 +!
        THEN
    REPEAT
    DROP Z1 @ 0= IF Z4 @ ELSE 0 THEN ;
DEFER CF-STRCHR
' (STRCHR) IS CF-STRCHR

: (STRRCHR) ( s c -- a )
    Z2 ! Z1 !
    0 Z4 !
    BEGIN Z1 @ C@ DUP WHILE
        DROP
        Z1 @ C@ Z2 @ C8 = IF Z1 @ Z4 ! THEN
        1 Z1 +!
    REPEAT
    DROP
    Z1 @ C@ Z2 @ C8 = IF Z1 @ ELSE Z4 @ THEN ;
DEFER CF-STRRCHR
' (STRRCHR) IS CF-STRRCHR

: (STRCAT) ( d s -- d )
    OVER Z4 !
    BEGIN DUP C@ WHILE 1+ REPEAT
    SWAP CF-STRCPY DROP
    Z4 @ ;
DEFER CF-STRCAT
' (STRCAT) IS CF-STRCAT

: (STRNCAT) ( d s n -- d )
    Z3 ! Z1 ! Z2 !
    Z2 @
    BEGIN DUP C@ WHILE 1+ REPEAT
    Z4 !
    BEGIN Z3 @ 0> Z1 @ C@ AND WHILE
        Z1 @ C@ Z4 @ C!
        1 Z1 +!  1 Z4 +!  -1 Z3 +!
    REPEAT
    0 Z4 @ C!
    Z2 @ ;
DEFER CF-STRNCAT
' (STRNCAT) IS CF-STRNCAT

: (STRNCMP) ( a b n -- n )
    Z3 ! Z2 ! Z1 !
    0
    BEGIN DUP 0= Z3 @ 0> AND WHILE
        DROP
        Z1 @ C@ Z2 @ C@ - DUP IF
            C16  0 Z3 !
        ELSE
            DROP
            Z1 @ C@ 0= IF 0 Z3 ! ELSE
                1 Z1 +!  1 Z2 +!  -1 Z3 +!
            THEN
            0
        THEN
    REPEAT ;
DEFER CF-STRNCMP
' (STRNCMP) IS CF-STRNCMP

: (STRNCPY) ( d s n -- d )
    Z3 ! Z1 ! Z2 !
    Z2 @ Z4 !
    BEGIN Z3 @ 0> Z1 @ C@ AND WHILE
        Z1 @ C@ Z2 @ C!
        1 Z1 +!  1 Z2 +!  -1 Z3 +!
    REPEAT
    BEGIN Z3 @ 0> WHILE
        0 Z2 @ C!
        1 Z2 +!  -1 Z3 +!
    REPEAT
    Z4 @ ;
DEFER CF-STRNCPY
' (STRNCPY) IS CF-STRNCPY

: (STRSPN) ( s accept -- n )
    Z1 ! Z2 !
    0
    BEGIN
        Z2 @ OVER + C@ DUP
    WHILE
        Z1 @ SWAP CF-STRCHR IF 1+ ELSE DROP 0 Z2 ! THEN
    REPEAT
    DROP ;
DEFER CF-STRSPN
' (STRSPN) IS CF-STRSPN

: (STRCSPN) ( s reject -- n )
    Z1 ! Z2 !
    0
    BEGIN
        Z2 @ OVER + C@ DUP
    WHILE
        Z1 @ SWAP CF-STRCHR IF DROP 0 Z2 ! ELSE 1+ THEN
    REPEAT
    DROP ;
DEFER CF-STRCSPN
' (STRCSPN) IS CF-STRCSPN

: (STRPBRK) ( s accept -- a )
    Z1 ! Z2 !
    0 Z4 !
    BEGIN Z2 @ C@ Z4 @ 0= AND WHILE
        Z2 @ C@ Z1 @ CF-STRCHR IF Z2 @ Z4 ! ELSE 1 Z2 +! THEN
    REPEAT
    Z4 @ ;
DEFER CF-STRPBRK
' (STRPBRK) IS CF-STRPBRK

: (STRSTR) ( hay needle -- a )
    Z1 ! Z2 !
    Z1 @ C@ 0= IF Z2 @ ELSE
        0 Z4 !
        BEGIN Z2 @ C@ Z4 @ 0= AND WHILE
            Z2 @ Z1 @ CF-STRNCMP
            Z1 @ CF-STRLEN = 0= IF Z2 @ Z4 ! ELSE 1 Z2 +! THEN
        REPEAT
        Z4 @
    THEN ;
DEFER CF-STRSTR
' (STRSTR) IS CF-STRSTR

\ ---------- stdlib ----------

: (ABS) ( n -- n )  C16 DUP 0< IF CNEG THEN ;
DEFER CF-ABS
' (ABS) IS CF-ABS

: (ATOI) ( a -- n )
    BEGIN DUP C@ (ISSPACE) WHILE 1+ REPEAT
    DUP C@ [CHAR] + = IF 1+ THEN
    DUP C@ [CHAR] - = IF 1+ 1 ELSE 0 THEN >R
    0 SWAP
    BEGIN
        DUP C@
        DUP 48 >= OVER 57 <= AND
    WHILE
        48 -
        ROT 10 C* C+
        SWAP 1+
    REPEAT
    DROP DROP
    R> IF CNEG THEN ;
DEFER CF-ATOI
' (ATOI) IS CF-ATOI

VARIABLE CRAND
1 CRAND !

: (SRAND) ( n -- n )  C16 DUP CRAND ! ;
DEFER CF-SRAND
' (SRAND) IS CF-SRAND

: (RAND) ( -- n )
    CRAND @ 1103515245 * 12345 + C16
    DUP CRAND ! ;
DEFER CF-RAND
' (RAND) IS CF-RAND

\ ---------- printf subset ----------
\ Compiled calls pass every argument, then the count.
\ printf(fmt, ...)            kind 0, format is argument 0
\ sprintf(buf, fmt, ...)      kind 1, format is argument 1
\ fprintf(fh, fmt, ...)       kind 2, format is argument 1 (fh ignored)

CREATE PARG 24 CELLS ALLOT
VARIABLE PARGN
VARIABLE PARGI
VARIABLE PSPMODE
VARIABLE PSPTR
VARIABLE PCOUNT
CREATE PNUMB 16 ALLOT

: VLOAD ( x1..xn n -- )
    DUP 0 <= IF DROP ELSE
        DUP PARGN !
        0 DO
            PARGN @ 1- I - CELLS PARG + !
        LOOP
    THEN ;

: PCH ( c -- )
    1 PCOUNT +!
    PSPMODE @ IF
        PSPTR @ C!  1 PSPTR +!
    ELSE
        CF-PUTC DROP
    THEN ;

: PTYPE ( a n -- )
    0 ?DO DUP I + C@ PCH LOOP DROP ;

: PWID ( a n width zero? -- )
    >R
    OVER - DUP 0> IF
        R> IF 48 ELSE 32 THEN
        SWAP 0 DO DUP PCH LOOP DROP
    ELSE
        DROP R> DROP
    THEN
    PTYPE ;

: P-SDEC ( n width zero? -- )
    ROT C16
    DUP -32768 = IF
        DROP S" -32768" ROT ROT PWID
    ELSE
        DUP 0< >R
        ABS
        0 <# #S #>
        R> IF
            \ prepend '-'
            PNUMB 1+ SWAP CMOVE
            [CHAR] - PNUMB C!
            PNUMB OVER 1+
            ROT ROT PWID
        ELSE
            ROT ROT PWID
        THEN
    THEN ;

: P-UDEC ( u width zero? -- )
    ROT $FFFF AND
    0 <# #S #>
    ROT ROT PWID ;

: P-HEX ( u width zero? upper -- )
    >R
    ROT $FFFF AND
    0 <#  BEGIN DUP WHILE
            DUP 15 AND
            DUP 10 < IF 48 + ELSE 10 - R@ IF 65 ELSE 97 THEN + THEN
            HOLD
            4 RSHIFT
        REPEAT DROP
    #>
    R> DROP
    ROT ROT PWID ;

: VSTART ( kind -- fmt )
    DUP 1 = IF 1 PSPMODE !  0 CELLS PARG + @ PSPTR ! ELSE 0 PSPMODE ! THEN
    0= IF 0 CELLS PARG + @  1 ELSE 1 CELLS PARG + @  2 THEN
    PARGI !
    0 PCOUNT ! ;

: VARG ( -- x )
    PARGI @ CELLS PARG + @
    1 PARGI +! ;

: VFMT ( fmt -- n )
    BEGIN DUP C@ DUP WHILE
        DUP [CHAR] % = IF
            DROP 1+
            0 >R
            DUP C@ [CHAR] 0 = IF 1+ R> DROP 1 >R THEN
            0
            BEGIN DUP 10 * OVER C@ 48 - +
                  OVER C@ 48 >= OVER C@ 57 <= AND
            WHILE
                NIP 1+
            REPEAT
            DROP
            OVER C@
            DUP [CHAR] d = IF
                DROP VARG ROT ROT R> P-SDEC
            ELSE DUP [CHAR] u = IF
                DROP VARG ROT ROT R> P-UDEC
            ELSE DUP [CHAR] x = IF
                DROP VARG ROT ROT R> 0 P-HEX
            ELSE DUP [CHAR] X = IF
                DROP VARG ROT ROT R> 1 P-HEX
            ELSE DUP [CHAR] c = IF
                DROP R> DROP VARG PCH
            ELSE DUP [CHAR] s = IF
                DROP R> DROP VARG
                DUP CF-STRLEN PTYPE
            ELSE DUP [CHAR] % = IF
                DROP R> DROP [CHAR] % PCH
            ELSE
                DROP R> DROP [CHAR] % PCH
            THEN THEN THEN THEN THEN THEN THEN
            1+
        ELSE
            PCH 1+
        THEN
    REPEAT
    DROP DROP
    PSPMODE @ IF 0 PSPTR @ C! THEN
    0 PSPMODE !
    PCOUNT @ ;

: VPRINT ( x1..xn n kind -- n )
    >R VLOAD R> VSTART VFMT ;

: (PRINTF) ( x1..xn n -- n )  0 VPRINT ;
: (SPRINTF) ( x1..xn n -- n )  1 VPRINT ;
: (FPRINTF) ( x1..xn n -- n )  2 VPRINT ;

DEFER CF-PRINTF
' (PRINTF) IS CF-PRINTF
DEFER CF-SPRINTF
' (SPRINTF) IS CF-SPRINTF
DEFER CF-FPRINTF
' (FPRINTF) IS CF-FPRINTF

\ ---------- stdio stubs ----------
\ fopen returns 0. fprintf prints on the console and ignores the handle.

: (FOPEN) ( name mode -- n )  2DROP 0 ;
DEFER CF-FOPEN
' (FOPEN) IS CF-FOPEN
DEFER CF-FCLOSE
' (DROP0) IS CF-FCLOSE
DEFER CF-FGETC
' (DROP0) IS CF-FGETC
DEFER CF-REMOVE
' (DROP0) IS CF-REMOVE

: (FPUTC) ( c fh -- n )  DROP CF-PUTC ;
DEFER CF-FPUTC
' (FPUTC) IS CF-FPUTC

: (FPUTS) ( s fh -- n )  DROP DUP CF-STRLEN 0 DO DUP I + C@ CF-PUTC DROP LOOP DROP 0 ;
DEFER CF-FPUTS
' (FPUTS) IS CF-FPUTS

: (FGETS) ( s n fh -- s )  2DROP 0 OVER C! ;
DEFER CF-FGETS
' (FGETS) IS CF-FGETS

: (PUTS) ( s -- n )
    DUP CF-STRLEN 0 DO DUP I + C@ CF-PUTC DROP LOOP DROP
    10 CF-PUTC DROP 0 ;
DEFER CF-PUTS
' (PUTS) IS CF-PUTS

\ ---------- self check ----------

: CC64-RT-FAIL ( a u -- )  CR ." CC64-RT FAIL: " TYPE CR ;

CREATE CC64-RT-H 104 C, 101 C, 108 C, 108 C, 111 C, 0 C,
CREATE CC64-RT-A 49 C, 50 C, 51 C, 0 C,
CREATE CC64-RT-B 32 C, 45 C, 49 C, 50 C, 120 C, 0 C,

: CC64-RT-TEST ( -- )
    8 -3 C/ -3 = 0= IF S" 8/-3" CC64-RT-FAIL THEN
    -8 3 C/ -3 = 0= IF S" -8/3" CC64-RT-FAIL THEN
    -8 -3 C/ 2 = 0= IF S" -8/-3" CC64-RT-FAIL THEN
    8 3 C/ 2 = 0= IF S" 8/3" CC64-RT-FAIL THEN
    -32768 10 C/ -3277 = 0= IF S" -32768/10" CC64-RT-FAIL THEN
    8 -3 CMOD -1 = 0= IF S" 8%-3" CC64-RT-FAIL THEN
    -8 3 CMOD 1 = 0= IF S" -8%3" CC64-RT-FAIL THEN
    -8 -3 CMOD -2 = 0= IF S" -8%-3" CC64-RT-FAIL THEN
    18 -7 CMOD -3 = 0= IF S" 18%-7" CC64-RT-FAIL THEN
    -18 7 CMOD 3 = 0= IF S" -18%7" CC64-RT-FAIL THEN
    128 256 C* -32768 = 0= IF S" 128*256" CC64-RT-FAIL THEN
    -1 14 CSHL -16384 = 0= IF S" -1<<14" CC64-RT-FAIL THEN
    -1 1 CSHR -1 = 0= IF S" -1>>1" CC64-RT-FAIL THEN
    -320 5 CSHR -10 = 0= IF S" -320>>5" CC64-RT-FAIL THEN
    32767 1 C+ -32768 = 0= IF S" 32767+1" CC64-RT-FAIL THEN
    -32768 CNEG -32768 = 0= IF S" neg min" CC64-RT-FAIL THEN
    CC64-RT-H CF-STRLEN 5 = 0= IF S" strlen" CC64-RT-FAIL THEN
    CC64-RT-A CF-ATOI 123 = 0= IF S" atoi" CC64-RT-FAIL THEN
    CC64-RT-B CF-ATOI -12 = 0= IF S" atoi neg" CC64-RT-FAIL THEN
    ." CC64 runtime checked" CR ;
