\ CC64.FTH  — Small-C to EditForth translator.
\ The C language, the tests, and the C library sources are Philip Zembrod's
\ cc64, Copyright (c) 1989-2021, BSD 3-clause. See COPYING. Those .c and .h
\ files are the original sources.
\
\ This Forth file is a translator written for EditForth's 64-bit cells.
\ The original cc64 compiler is 16-bit VolksForth and writes 6502 code.
\ VolksForth is not included. This file emits colon definitions and
\ contains no CODE words. cc64 ints stay signed 16-bit values inside a
\ 64-bit cell. sizeof still reports char 1, int 2, pointer 2. Pointer
\ values are host addresses. Generated control flow uses IF ELSE THEN
\ BEGIN WHILE REPEAT UNTIL, and does not use EXIT.
\
\ After the program text is complete, a pass formats it. The pass breaks
\ a line at IF, ELSE, THEN, BEGIN, WHILE, REPEAT, and UNTIL, and indents
\ the enclosed words two spaces per level. A token that would push the
\ line past 72 columns starts a new line. The words and the spaces between
\ them stay as they were emitted. Line breaks already in the text stay.

ANEW CC64_MODULE
ONLY FORTH ALSO DEFINITIONS DECIMAL

200000 CONSTANT CX-MAINN
200000 CONSTANT CX-BODYN
100000 CONSTANT CX-HOISTN
16384 CONSTANT CX-STEPN

CREATE CX-MAIN  CX-MAINN ALLOT
CREATE CX-BODY  CX-BODYN ALLOT
CREATE CX-HOIST CX-HOISTN ALLOT
CREATE CX-STEP  CX-STEPN ALLOT
VARIABLE CX-ML  VARIABLE CX-BL  VARIABLE CX-HL  VARIABLE CX-SL
VARIABLE CX-SINK  VARIABLE CX-NOEMIT  VARIABLE CX-SV
VARIABLE CX-FA  VARIABLE CX-FAN
VARIABLE CX-FIND  VARIABLE CX-FBOL  VARIABLE CX-FCOL

: CX-DEST ( -- a )
    CX-SINK @ 4 = IF CX-HOIST ELSE
    CX-SINK @ 3 = IF CX-BODY ELSE
    CX-SINK @ 2 = IF CX-STEP ELSE CX-MAIN THEN THEN THEN ;
: CX-LIM ( -- n )
    CX-SINK @ 4 = IF CX-HOISTN ELSE
    CX-SINK @ 3 = IF CX-BODYN ELSE
    CX-SINK @ 2 = IF CX-STEPN ELSE CX-MAINN THEN THEN THEN ;
: CX-LENV ( -- a )
    CX-SINK @ 4 = IF CX-HL ELSE
    CX-SINK @ 3 = IF CX-BL ELSE
    CX-SINK @ 2 = IF CX-SL ELSE CX-ML THEN THEN THEN ;

: CX-CH ( c -- )
    CX-NOEMIT @ IF DROP ELSE
        CX-LENV @ CX-LIM >= IF
            ." CC64: output full" CR -1 THROW
        THEN
        CX-DEST CX-LENV @ + C!
        1 CX-LENV +!
    THEN ;

: CX-TYPE ( a u -- )
    BEGIN DUP WHILE OVER C@ CX-CH 1- SWAP 1+ SWAP REPEAT 2DROP ;
: CX-CR ( -- )  10 CX-CH ;
: CX-NUM ( n -- )
    DUP 0< IF [CHAR] - CX-CH NEGATE THEN
    0 <# #S #> CX-TYPE BL CX-CH ;
: CX-UNAME ( a u -- )
    BEGIN DUP WHILE
        OVER C@ DUP 97 >= OVER 122 <= AND IF 32 - THEN CX-CH
        1- SWAP 1+ SWAP
    REPEAT 2DROP ;

VARIABLE CXS-F
: CXS= ( a1 u1 a2 u2 -- f )
    ROT OVER <> IF DROP 2DROP 0 ELSE
        1 CXS-F !
        0 DO 2DUP I + C@ SWAP I + C@ <> IF 0 CXS-F ! THEN LOOP
        2DROP CXS-F @
    THEN ;

\ ---------- source files ----------

5 CONSTANT CX-LMAX
512 CONSTANT CX-PATHN
CREATE ISRC 5 CELLS ALLOT
CREATE ILEN 5 CELLS ALLOT
CREATE ICP  5 CELLS ALLOT
CREATE ILN  5 CELLS ALLOT
CREATE IBOL 5 CELLS ALLOT
CREATE ILU  5 CELLS ALLOT
CREATE IPATH CX-LMAX CX-PATHN * ALLOT
VARIABLE ILVL
VARIABLE CX-SRC  VARIABLE CX-LEN  VARIABLE CX-CP
VARIABLE CX-LN   VARIABLE CX-BOL  VARIABLE CX-TK
VARIABLE CX-TA   VARIABLE CX-TU   VARIABLE CX-TN
VARIABLE CX-TP   VARIABLE CX-REP  VARIABLE CX-DBG
CREATE CX-POOL 65536 ALLOT
VARIABLE CX-PP
32 CONSTANT CX-FMAX
CREATE CX-FREES CX-FMAX CELLS ALLOT
VARIABLE CX-NFREE
VARIABLE CX-I  VARIABLE CX-F  VARIABLE CX-CUT
VARIABLE H-A  VARIABLE H-U  VARIABLE H-D
CREATE CX-CAT 1024 ALLOT
CREATE CX-RAW 160 ALLOT
VARIABLE CX-RAWU
CREATE CX-RNAM 160 ALLOT
VARIABLE CX-RNU
CREATE CX-INCDIR CX-PATHN ALLOT
VARIABLE CX-INCDIRU

: CX-KEEP ( a -- )
    CX-NFREE @ CX-FMAX < IF
        CX-NFREE @ CELLS CX-FREES + !  1 CX-NFREE +!
    ELSE DROP THEN ;
: CX-RELEASE ( -- )
    CX-NFREE @ DUP 0> IF
        0 DO I CELLS CX-FREES + @ FREE DROP LOOP
    ELSE DROP THEN
    0 CX-NFREE ! ;
: CX-PADDR ( lvl -- a )  CX-PATHN * IPATH + ;
VARIABLE CX-DA  VARIABLE CX-DU  VARIABLE CX-JA  VARIABLE CX-JU

: CX-SETPATH ( a u lvl -- )
    CX-I !  CX-DU !  CX-DA !
    CX-DU @ CX-I @ CELLS ILU + !
    CX-DA @ CX-I @ CX-PADDR CX-DU @ MOVE ;
: CX-PATH ( lvl -- a u )
    DUP CX-PADDR SWAP CELLS ILU + @ ;

: CC64-INCDIR ( a u -- )
    DUP CX-PATHN 1- > IF ." CC64-INCDIR: path too long" CR 2DROP ELSE
        DUP CX-INCDIRU !  CX-INCDIR SWAP MOVE
    THEN ;

: CX-DIRNAME ( a u -- a u2 )
    BEGIN
        DUP 0= IF 1 ELSE
            1-
            2DUP + C@ [CHAR] / = IF 1+ 1 ELSE 0 THEN
        THEN
    UNTIL ;

: CX-JOIN ( da du na nu -- a u )
    CX-JU ! CX-JA !  CX-DU ! CX-DA !
    CX-DU @ CX-JU @ + 1000 > IF ." CC64: path too long" CR -1 THROW THEN
    CX-DA @ CX-CAT CX-DU @ MOVE
    CX-JA @ CX-CAT CX-DU @ + CX-JU @ MOVE
    CX-CAT  CX-DU @ CX-JU @ + ;

: CX-EXISTS ( a u -- f )
    R/O BIN OPEN-FILE
    IF DROP 0 ELSE CLOSE-FILE DROP -1 THEN ;

\ (SLURP) lives in SYSVOC after vocsys, so the compiler reads files itself.
\ OPEN-FILE leaves ( fileid ior ). IF consumes ior, so the failure
\ path drops only the fileid.
: CX-SLURP ( a u -- addr len )
    2DUP R/O BIN OPEN-FILE
    IF DROP S" can't open: " TYPE TYPE CR -38 THROW THEN
    >R 2DROP
    R@ FILE-SIZE THROW DROP
    DUP 0= IF
        R> CLOSE-FILE THROW PAD 0
    ELSE
        DUP ALLOCATE THROW SWAP
        2DUP R@ READ-FILE THROW NIP
        R> CLOSE-FILE THROW
    THEN ;

: CX-TRY ( a u -- addr len -1 | 0 )
    2DUP CX-EXISTS IF CX-SLURP -1 ELSE 2DROP 0 THEN ;

: CX-TRYONE ( da du na nu -- addr len pa pu -1 | 0 )
    CX-JOIN 2DUP CX-TRY IF 2SWAP -1 ELSE 2DROP 0 THEN ;

: CX-PUSHSRC ( -- )
    ILVL @ 4 >= IF ." CC64: include nested too deep" CR -1 THROW THEN
    ILVL @
    CX-SRC @ OVER CELLS ISRC + !
    CX-LEN @ OVER CELLS ILEN + !
    CX-CP @ OVER CELLS ICP + !
    CX-LN @ OVER CELLS ILN + !
    CX-BOL @ OVER CELLS IBOL + !
    DROP
    1 ILVL +! ;

: CX-POPSRC ( -- )
    ILVL @ 0> IF
        -1 ILVL +!
        ILVL @
        DUP CELLS ISRC + @ CX-SRC !
        DUP CELLS ILEN + @ CX-LEN !
        DUP CELLS ICP + @ CX-CP !
        DUP CELLS ILN + @ CX-LN !
        CELLS IBOL + @ CX-BOL !
    THEN ;

: CX-USEFILE ( addr len pa pu -- )
    CX-PUSHSRC
    ILVL @ CX-SETPATH
    DUP 0> IF OVER CX-KEEP THEN
    CX-LEN ! CX-SRC !
    0 CX-CP !  1 CX-LN !  1 CX-BOL ! ;

: CX-HOLD ( a u -- a2 u )
    DUP 0= IF DROP DROP PAD 0 ELSE
        H-U ! H-A !
        H-U @ ALLOCATE THROW H-D !
        H-A @ H-D @ H-U @ MOVE
        H-D @ H-U @
    THEN ;

\ ---------- symbols ----------
\ 0 name-a  1 name-u  2 kind  3 typ  4 ptr  5 arr  6 stor
\ 7 slot  8 value  9 deferred  10 defined  11 funcptr  12 narg

512 CONSTANT SYMN
CREATE SYMS SYMN 16 * CELLS ALLOT
VARIABLE #SYMS
CREATE NPOOL 32768 ALLOT
VARIABLE NPP
VARIABLE SF-I

: SADDR ( field index -- a )  16 * + CELLS SYMS + ;
: S! ( n field index -- )  SADDR ! ;
: S@ ( field index -- n )  SADDR @ ;
: SNAME ( i -- a u )  DUP 0 SWAP S@  SWAP 1 SWAP S@ ;
: SYMKIND ( i -- k )  2 SWAP S@ ;
: SYMTYP ( i -- t )   3 SWAP S@ ;
: SYMPTR ( i -- p )   4 SWAP S@ ;
: SYMARR ( i -- a )   5 SWAP S@ ;
: SYMSTO ( i -- s )   6 SWAP S@ ;
: SYMSLOT ( i -- s )  7 SWAP S@ ;
: SYMVAL ( i -- n )   8 SWAP S@ ;
: SYMFP ( i -- f )    11 SWAP S@ ;

: N, ( a u -- a2 u )
    DUP NPP @ + 32000 > IF ." CC64: name pool full" CR -1 THROW THEN
    NPOOL NPP @ + H-D !
    H-U ! H-A !
    H-A @ H-D @ H-U @ MOVE
    H-D @  H-U @ DUP NPP +! ;

: SYMFIND ( a u -- i|-1 )
    -1 SF-I !
    #SYMS @ 1-
    BEGIN DUP 0< 0= WHILE
        >R
        SF-I @ 0< IF 2DUP R@ SNAME CXS= IF R@ SF-I ! THEN THEN
        R> 1-
    REPEAT DROP 2DROP SF-I @ ;

: SYMAD ( a u -- index )
    #SYMS @ SYMN >= IF ." CC64: too many symbols" CR -1 THROW THEN
    N,
    #SYMS @ CX-I !
    CX-I @ 16 * CELLS SYMS + 16 CELLS ERASE
    1 CX-I @ S!
    0 CX-I @ S!
    1 #SYMS +!
    CX-I @ ;

: CX-DEFCONST ( a u n -- )
    >R SYMAD
    DUP >R
    1 2 R@ S!
    0 3 R@ S!
    R> R> SWAP 8 SWAP S! DROP ;

\ ---------- runtime name table ----------

VARIABLE CX-UL
CREATE CX-UP 128 ALLOT

: CX-UPPER ( a u -- )
    DUP 120 > IF DROP 120 THEN
    DUP CX-UL !
    DUP 0= IF DROP DROP ELSE
        0 DO DUP I + C@ DUP 97 >= OVER 122 <= AND IF 32 - THEN
            CX-UP I + C! LOOP DROP
    THEN ;

: CX-RT1 ( a u -- )  CX-UP CX-UL @ 2SWAP CXS= IF 1 CX-F ! THEN ;

: CX-RT? ( a u -- f )
    CX-UPPER  0 CX-F !
    S" PUTC" CX-RT1       S" PUTCHAR" CX-RT1    S" NOCONST" CX-RT1
    S" _OPEN" CX-RT1      S" _CLOSE" CX-RT1     S" _CHKOUT" CX-RT1
    S" __CHKOUT" CX-RT1   S" __CHKIN" CX-RT1    S" _READST" CX-RT1
    S" _CLRCHN" CX-RT1    S" _CLALL" CX-RT1     S" __OPEN" CX-RT1
    S" _UNLSN" CX-RT1     S" _UNTLK" CX-RT1     S" _CHRIN" CX-RT1
    S" _GETIN" CX-RT1     S" _ACPTR" CX-RT1     S" GETCHAR" CX-RT1
    S" _CHROUT" CX-RT1    S" _CIOUT" CX-RT1     S" _LISTEN" CX-RT1
    S" _SECOND" CX-RT1    S" _TALK" CX-RT1      S" _TKSA" CX-RT1
    S" ISSPACE" CX-RT1    S" ISDIGIT" CX-RT1    S" ISUPPER" CX-RT1
    S" ISLOWER" CX-RT1    S" ISALPHA" CX-RT1    S" ISALNUM" CX-RT1
    S" TOLOWER" CX-RT1    S" TOUPPER" CX-RT1
    S" STRLEN" CX-RT1     S" STRCMP" CX-RT1     S" STRCPY" CX-RT1
    S" MEMCHR" CX-RT1     S" MEMCMP" CX-RT1     S" MEMCPY" CX-RT1
    S" MEMSET" CX-RT1     S" MEMMOVE" CX-RT1    S" STRCHR" CX-RT1
    S" STRRCHR" CX-RT1    S" STRCAT" CX-RT1     S" STRNCAT" CX-RT1
    S" STRNCMP" CX-RT1    S" STRNCPY" CX-RT1    S" STRSPN" CX-RT1
    S" STRCSPN" CX-RT1    S" STRPBRK" CX-RT1    S" STRSTR" CX-RT1
    S" ABS" CX-RT1        S" ATOI" CX-RT1       S" SRAND" CX-RT1
    S" RAND" CX-RT1
    S" PRINTF" CX-RT1     S" SPRINTF" CX-RT1    S" FPRINTF" CX-RT1
    S" FOPEN" CX-RT1      S" FCLOSE" CX-RT1     S" FGETC" CX-RT1
    S" REMOVE" CX-RT1     S" FPUTC" CX-RT1      S" FPUTS" CX-RT1
    S" FGETS" CX-RT1      S" PUTS" CX-RT1
    CX-F @ ;

\ ---------- lexer ----------

: CX-ERR ( a u -- )
    ." CC64 line " CX-LN @ 0 .R ." : " TYPE ."  near `"
    CX-TU @ 0= IF ." eof" ELSE CX-TA @ CX-TU @ TYPE THEN
    ." `" CR -1 THROW ;

: CX-PEEK ( -- c )
    CX-CP @ CX-LEN @ >= IF 0 ELSE CX-SRC @ CX-CP @ + C@ THEN ;
: CX-GETC ( -- c )  CX-PEEK DUP IF 1 CX-CP +! THEN ;
: CX-NL ( -- )  1 CX-LN +!  1 CX-BOL ! ;
: CX-SPELL ( -- )
    CX-SRC @ CX-TP @ + CX-TA !   CX-CP @ CX-TP @ - CX-TU ! ;

: CX-HEXDIG ( c -- n f )
    DUP 48 >= OVER 57 <= AND IF 48 - -1 ELSE
    DUP 65 >= OVER 70 <= AND IF 55 - -1 ELSE
    DUP 97 >= OVER 102 <= AND IF 87 - -1 ELSE
    DROP 0 0 THEN THEN THEN ;

: CX-NUMLEX ( -- )
    0 CX-TN !
    CX-PEEK 48 = IF
        CX-GETC DROP
        CX-PEEK 120 = CX-PEEK 88 = OR IF
            CX-GETC DROP
            BEGIN CX-PEEK CX-HEXDIG WHILE
                CX-TN @ 16 * + CX-TN !  CX-GETC DROP
            REPEAT DROP
        ELSE
            BEGIN CX-PEEK DUP 48 >= OVER 57 <= AND WHILE
                48 - CX-TN @ 10 * + CX-TN !  CX-GETC DROP
            REPEAT DROP
        THEN
    ELSE
        BEGIN CX-PEEK DUP 48 >= OVER 57 <= AND WHILE
            48 - CX-TN @ 10 * + CX-TN !  CX-GETC DROP
        REPEAT DROP
    THEN
    2 CX-TK ! ;

: CX-ESC ( -- c )
    CX-GETC
    DUP [CHAR] n = IF DROP 10 ELSE
    DUP [CHAR] r = IF DROP 13 ELSE
    DUP [CHAR] t = IF DROP 9 ELSE
    DUP [CHAR] f = IF DROP 12 ELSE
    DUP [CHAR] v = IF DROP 11 ELSE
    DUP 48 >= OVER 55 <= AND IF
        48 -
        2 0 DO
            CX-PEEK DUP 48 >= OVER 55 <= AND IF
                48 - SWAP 8 * +  CX-GETC DROP
            ELSE DROP LEAVE THEN
        LOOP
    THEN THEN THEN THEN THEN THEN ;

: CX-CHARLEX ( -- )
    CX-GETC DROP
    CX-PEEK [CHAR] \ = IF CX-GETC DROP CX-ESC ELSE CX-GETC THEN
    CX-TN !
    CX-PEEK [CHAR] ' = IF CX-GETC DROP THEN
    4 CX-TK ! ;

VARIABLE CX-SS
: CX-STRLEX ( -- )
    CX-GETC DROP
    CX-PP @ CX-SS !
    BEGIN CX-PEEK DUP 0= OVER [CHAR] " = OR 0= WHILE
        DROP
        CX-PEEK 10 = CX-PEEK 13 = OR IF
            ." CC64: unterminated string" CR -1 THROW
        THEN
        CX-PEEK [CHAR] \ = IF CX-GETC DROP CX-ESC ELSE CX-GETC THEN
        CX-PP @ CX-POOL + C!  1 CX-PP +!
    REPEAT DROP
    CX-PEEK [CHAR] " = IF CX-GETC DROP THEN
    0 CX-PP @ CX-POOL + C!  1 CX-PP +!
    CX-POOL CX-SS @ + CX-TA !
    CX-PP @ CX-SS @ - CX-TU !
    3 CX-TK ! ;

: CX-IDCH? ( c -- f )
    DUP 48 >= OVER 57 <= AND >R
    DUP 65 >= OVER 90 <= AND >R
    DUP 97 >= OVER 122 <= AND
    R> OR R> OR
    SWAP [CHAR] _ = OR ;

: CX-IDENT ( -- )
    BEGIN CX-PEEK CX-IDCH? IF CX-GETC DROP 0 ELSE 1 THEN UNTIL
    1 CX-TK ! ;

: CX-LEX1 ( c -- )
    CX-CP @ 1- CX-TP !
    DUP [CHAR] / = IF DROP
        CX-PEEK [CHAR] = = IF CX-GETC DROP -14 CX-TK ! ELSE 47 CX-TK ! THEN
    ELSE DUP [CHAR] * = IF DROP
        CX-PEEK [CHAR] = = IF CX-GETC DROP -13 CX-TK ! ELSE 42 CX-TK ! THEN
    ELSE DUP [CHAR] % = IF DROP
        CX-PEEK [CHAR] = = IF CX-GETC DROP -15 CX-TK ! ELSE 37 CX-TK ! THEN
    ELSE DUP [CHAR] ^ = IF DROP
        CX-PEEK [CHAR] = = IF CX-GETC DROP -18 CX-TK ! ELSE 94 CX-TK ! THEN
    ELSE DUP [CHAR] ! = IF DROP
        CX-PEEK [CHAR] = = IF CX-GETC DROP -2 CX-TK ! ELSE 33 CX-TK ! THEN
    ELSE DUP [CHAR] = = IF DROP
        CX-PEEK [CHAR] = = IF CX-GETC DROP -1 CX-TK ! ELSE 61 CX-TK ! THEN
    ELSE DUP [CHAR] + = IF DROP
        CX-PEEK [CHAR] + = IF CX-GETC DROP -9 CX-TK ! ELSE
        CX-PEEK [CHAR] = = IF CX-GETC DROP -11 CX-TK ! ELSE 43 CX-TK ! THEN THEN
    ELSE DUP [CHAR] - = IF DROP
        CX-PEEK [CHAR] - = IF CX-GETC DROP -10 CX-TK ! ELSE
        CX-PEEK [CHAR] = = IF CX-GETC DROP -12 CX-TK ! ELSE 45 CX-TK ! THEN THEN
    ELSE DUP [CHAR] | = IF DROP
        CX-PEEK [CHAR] | = IF CX-GETC DROP -6 CX-TK ! ELSE
        CX-PEEK [CHAR] = = IF CX-GETC DROP -17 CX-TK ! ELSE 124 CX-TK ! THEN THEN
    ELSE DUP [CHAR] & = IF DROP
        CX-PEEK [CHAR] & = IF CX-GETC DROP -5 CX-TK ! ELSE
        CX-PEEK [CHAR] = = IF CX-GETC DROP -16 CX-TK ! ELSE 38 CX-TK ! THEN THEN
    ELSE DUP [CHAR] < = IF DROP
        CX-PEEK [CHAR] = = IF CX-GETC DROP -3 CX-TK ! ELSE
        CX-PEEK [CHAR] < = IF CX-GETC DROP
            CX-PEEK [CHAR] = = IF CX-GETC DROP -19 CX-TK ! ELSE -7 CX-TK ! THEN
        ELSE 60 CX-TK ! THEN THEN
    ELSE DUP [CHAR] > = IF DROP
        CX-PEEK [CHAR] = = IF CX-GETC DROP -4 CX-TK ! ELSE
        CX-PEEK [CHAR] > = IF CX-GETC DROP
            CX-PEEK [CHAR] = = IF CX-GETC DROP -20 CX-TK ! ELSE -8 CX-TK ! THEN
        ELSE 62 CX-TK ! THEN THEN
    ELSE CX-TK !
    THEN THEN THEN THEN THEN THEN THEN THEN THEN THEN THEN THEN
    CX-SPELL ;

: CX-LINECOM ( -- )
    BEGIN CX-PEEK DUP 0= OVER 10 = OR OVER 13 = OR 0= WHILE
        DROP CX-GETC DROP
    REPEAT DROP ;

: CX-BLOCKCOM ( -- )
    CX-GETC DROP
    0 CX-F !
    BEGIN CX-F @ 0= WHILE
        CX-PEEK 0= IF ." CC64: unterminated comment" CR -1 THROW THEN
        CX-PEEK 13 = IF
            CX-GETC DROP  CX-PEEK 10 = IF CX-GETC DROP THEN  CX-NL
        ELSE CX-PEEK 10 = IF CX-GETC DROP CX-NL
        ELSE
            CX-GETC [CHAR] * = IF
                CX-PEEK [CHAR] / = IF CX-GETC DROP 1 CX-F ! THEN
            THEN
        THEN THEN
    REPEAT ;

: CX-RAWSPACE ( -- )
    BEGIN CX-PEEK DUP 32 = OVER 9 = OR OVER 12 = OR
        IF DROP CX-GETC DROP 0 ELSE DROP 1 THEN
    UNTIL ;

: CX-RAWID ( -- a u )
    0 CX-RAWU !
    BEGIN
        CX-PEEK DUP 48 >= OVER 57 <= AND
        OVER 65 >= OVER 90 <= AND OR
        OVER 97 >= OVER 122 <= AND OR
        OVER [CHAR] _ = OR
        IF DROP CX-GETC CX-RAW CX-RAWU @ + C!  1 CX-RAWU +!  0
        ELSE DROP 1 THEN
    UNTIL
    CX-RAW CX-RAWU @ ;

: CX-RAWNUM ( -- n )
    0 H-D !
    CX-PEEK 48 = IF
        CX-GETC DROP
        CX-PEEK 120 = CX-PEEK 88 = OR IF
            CX-GETC DROP
            BEGIN CX-PEEK CX-HEXDIG WHILE
                H-D @ 16 * + H-D !  CX-GETC DROP
            REPEAT DROP
        ELSE
            BEGIN CX-PEEK DUP 48 >= OVER 57 <= AND WHILE
                48 - H-D @ 10 * + H-D !  CX-GETC DROP
            REPEAT DROP
        THEN
    ELSE
        BEGIN CX-PEEK DUP 48 >= OVER 57 <= AND WHILE
            48 - H-D @ 10 * + H-D !  CX-GETC DROP
        REPEAT DROP
    THEN
    H-D @ ;

: CX-RAWCHAR ( -- n )
    CX-GETC DROP
    CX-PEEK [CHAR] \ = IF CX-GETC DROP CX-ESC ELSE CX-GETC THEN
    CX-PEEK [CHAR] ' = IF CX-GETC DROP THEN ;

: CX-RAWDEF ( -- )
    CX-RAWSPACE CX-RAWID
    DUP CX-RNU !  CX-RNAM SWAP MOVE
    CX-RAWSPACE
    0 CX-F !
    CX-PEEK [CHAR] - = IF CX-GETC DROP 1 CX-F ! CX-RAWSPACE THEN
    CX-PEEK [CHAR] + = IF CX-GETC DROP CX-RAWSPACE THEN
    CX-PEEK [CHAR] ' = IF CX-RAWCHAR ELSE
    CX-PEEK DUP 48 >= SWAP 57 <= AND IF CX-RAWNUM ELSE
        CX-RAWID SYMFIND DUP 0< IF S" bad #define" CX-ERR THEN SYMVAL
    THEN THEN
    CX-F @ IF NEGATE THEN
    CX-RNAM CX-RNU @ ROT CX-DEFCONST ;

: CX-SKIPEOL ( -- )
    BEGIN CX-PEEK DUP 0= OVER 10 = OR OVER 13 = OR 0= WHILE
        DROP CX-GETC DROP
    REPEAT DROP
    CX-PEEK 13 = IF CX-GETC DROP CX-PEEK 10 = IF CX-GETC DROP THEN CX-NL
    ELSE CX-PEEK 10 = IF CX-GETC DROP CX-NL THEN THEN ;

CREATE CX-INCNAME 256 ALLOT
VARIABLE CX-INCU
VARIABLE CX-ANG
CREATE CX-LIBP CX-PATHN ALLOT

\ LIBRARY-PATH is the installed library (Documents/EditForth/Library).
\ The host buffer is transient, so the result is copied here.
: CX-LIBCAT ( a u -- a2 u2 )
    CX-JU ! CX-JA !
    LIBRARY-PATH DUP 0= IF 2DROP PAD 0 EXIT THEN
    DUP CX-JU @ + 1+ CX-PATHN > IF 2DROP PAD 0 EXIT THEN
    CX-DU ! CX-DA !
    CX-DA @ CX-LIBP CX-DU @ MOVE
    CX-DA @ CX-DU @ 1- + C@ [CHAR] / <> IF
        [CHAR] / CX-LIBP CX-DU @ + C!
        1 CX-DU +!
    THEN
    CX-JA @ CX-LIBP CX-DU @ + CX-JU @ MOVE
    CX-LIBP CX-DU @ CX-JU @ + ;

: CX-HEAD? ( a u pa pu -- f )
    CX-JU ! CX-JA !
    DUP CX-JU @ < IF 2DROP 0 ELSE
        DROP CX-JU @ CX-JA @ CX-JU @ CXS=
    THEN ;

: CX-READINC ( -- a u endch )
    CX-RAWSPACE
    CX-PEEK [CHAR] " = IF [CHAR] " ELSE
    CX-PEEK [CHAR] < = IF [CHAR] > ELSE
        S" bad #include" CX-ERR 0
    THEN THEN
    >R CX-GETC DROP
    0 CX-INCU !
    BEGIN CX-PEEK DUP 0= OVER R@ = OR 0= WHILE
        DROP CX-GETC CX-INCNAME CX-INCU @ + C!  1 CX-INCU +!
        CX-INCU @ 250 > IF S" include name too long" CX-ERR THEN
    REPEAT DROP
    CX-PEEK R@ = IF CX-GETC DROP THEN
    CX-INCNAME CX-INCU @ R> ;

: CX-INCPATH ( na nu -- )
    0 H-D !
    CX-ANG @ 0= IF
        ILVL @ CX-PATH CX-DIRNAME 2OVER CX-TRYONE IF
            CX-USEFILE 1 H-D !
        THEN
    THEN
    H-D @ 0= CX-INCDIRU @ 0> AND IF
        CX-INCDIR CX-INCDIRU @ 2OVER CX-TRYONE IF CX-USEFILE 1 H-D ! THEN
    THEN
    H-D @ 0= IF
        S" CC64/c/include/" CX-LIBCAT
        DUP IF 2OVER CX-TRYONE IF CX-USEFILE 1 H-D ! THEN ELSE DROP THEN
    THEN
    H-D @ 0= IF
        S" /Users/thomaszimmer/Documents/XCodeProjects/EditForth/Forth/Resources/Library/CC64/c/include/"
        2OVER CX-TRYONE IF CX-USEFILE 1 H-D ! THEN
    THEN
    H-D @ 0= CX-ANG @ 0<> AND IF
        ILVL @ CX-PATH CX-DIRNAME 2OVER CX-TRYONE IF CX-USEFILE 1 H-D ! THEN
    THEN
    H-D @ 0= IF S" include not found" CX-ERR ELSE 2DROP THEN ;

: CX-DIRECT ( -- )
    CX-GETC DROP
    CX-RAWID
    2DUP S" include" CXS= IF
        2DROP CX-READINC [CHAR] > = IF 1 ELSE 0 THEN CX-ANG !
        CX-SKIPEOL CX-INCPATH
    ELSE 2DUP S" define" CXS= IF
        2DROP CX-RAWDEF CX-SKIPEOL
    ELSE 2DUP S" pragma" CXS= IF
        2DROP CX-SKIPEOL
    ELSE S" unsupported directive" CX-ERR
    THEN THEN THEN ;

: CX-WS ( -- )
    BEGIN
        CX-CP @ CX-LEN @ >= IF
            CX-REP @ 0= ILVL @ 0> AND IF CX-POPSRC 0 ELSE 1 THEN
        ELSE CX-PEEK 32 = CX-PEEK 9 = OR CX-PEEK 12 = OR IF
            CX-GETC DROP 0
        ELSE CX-PEEK 13 = IF
            CX-GETC DROP CX-PEEK 10 = IF CX-GETC DROP THEN CX-NL 0
        ELSE CX-PEEK 10 = IF
            CX-GETC DROP CX-NL 0
        ELSE CX-PEEK [CHAR] # = CX-BOL @ AND IF
            CX-DIRECT 0
        ELSE CX-PEEK [CHAR] / = IF
            CX-CP @ 1+ CX-LEN @ < IF
                CX-SRC @ CX-CP @ 1+ + C@
                DUP [CHAR] / = IF DROP CX-GETC DROP CX-LINECOM 0 ELSE
                [CHAR] * = IF CX-GETC DROP CX-BLOCKCOM 0 ELSE
                DROP 1 THEN THEN
            ELSE 1 THEN
        ELSE 1
        THEN THEN THEN THEN THEN THEN
    UNTIL ;

: CX-NEXT ( -- )
    CX-WS
    CX-CP @ CX-LEN @ >= IF
        0 CX-TK !  0 CX-TU !  0 CX-TN !
    ELSE
        0 CX-BOL !
        CX-CP @ CX-TP !
        CX-PEEK
        DUP 48 >= OVER 57 <= AND IF DROP CX-NUMLEX CX-SPELL ELSE
        DUP CX-IDCH? IF DROP CX-IDENT CX-SPELL ELSE
        DUP [CHAR] ' = IF DROP CX-CHARLEX CX-SPELL ELSE
        DUP [CHAR] " = IF DROP CX-CP @ CX-TP ! CX-STRLEX ELSE
        DROP CX-GETC CX-LEX1
        THEN THEN THEN THEN
    THEN
    CX-DBG @ IF ." TK " CX-TK @ . ." `" CX-TA @ CX-TU @ TYPE ." `" CR THEN ;

: CX-EXPECT ( tk -- )
    CX-TK @ OVER <> IF S" unexpected token" CX-ERR THEN
    DROP CX-NEXT ;

: CX-ID ( a u -- f )
    CX-TK @ 1 = IF CX-TA @ CX-TU @ CXS= ELSE 2DROP 0 THEN ;

\ ---------- constant expressions ----------

DEFER CX-CEX
: CX-CMODH ( n d -- r )  2DUP / * - ;
: CX-CUN ( -- n )
    CX-TK @ [CHAR] - = IF CX-NEXT RECURSE NEGATE ELSE
    CX-TK @ [CHAR] + = IF CX-NEXT RECURSE ELSE
    CX-TK @ [CHAR] ( = IF CX-NEXT CX-CEX [CHAR] ) CX-EXPECT ELSE
    CX-TK @ 2 = IF CX-TN @ CX-NEXT ELSE
    CX-TK @ 4 = IF CX-TN @ CX-NEXT ELSE
    CX-TK @ 1 = IF
        CX-TA @ CX-TU @ SYMFIND DUP 0< IF S" unknown constant" CX-ERR THEN
        SYMVAL CX-NEXT
    ELSE S" bad constant" CX-ERR 0
    THEN THEN THEN THEN THEN THEN ;

: CX-CMUL ( -- n )
    CX-CUN
    BEGIN CX-TK @ [CHAR] * = CX-TK @ [CHAR] / = OR CX-TK @ [CHAR] % = OR WHILE
        CX-TK @ CX-NEXT CX-CUN ROT
        DUP [CHAR] * = IF DROP * ELSE
        DUP [CHAR] / = IF DROP / ELSE DROP CX-CMODH THEN THEN
    REPEAT ;
: CX-CADD ( -- n )
    CX-CMUL
    BEGIN CX-TK @ [CHAR] + = CX-TK @ [CHAR] - = OR WHILE
        CX-TK @ [CHAR] - = CX-NEXT CX-CMUL SWAP IF - ELSE + THEN
    REPEAT ;
: CX-CSH ( -- n )
    CX-CADD
    BEGIN CX-TK @ -7 = CX-TK @ -8 = OR WHILE
        CX-TK @ -7 = CX-NEXT CX-CADD SWAP IF LSHIFT ELSE
            H-D !  H-D @ 0> IF H-D @ 0 DO 2/ LOOP THEN
        THEN
    REPEAT ;
: CX-CAND ( -- n )
    CX-CSH BEGIN CX-TK @ [CHAR] & = WHILE CX-NEXT CX-CSH AND REPEAT ;
: CX-CXOR ( -- n )
    CX-CAND BEGIN CX-TK @ [CHAR] ^ = WHILE CX-NEXT CX-CAND XOR REPEAT ;
: CX-COR ( -- n )
    CX-CXOR BEGIN CX-TK @ [CHAR] | = WHILE CX-NEXT CX-CXOR OR REPEAT ;
: (CX-CEX) ( -- n )  CX-COR ;
' (CX-CEX) IS CX-CEX

\ ---------- expression emitter ----------

VARIABLE DPTR  VARIABLE DARR  VARIABLE DFUN  VARIABLE DFP  VARIABLE DKR
VARIABLE DNU
CREATE DNAM 128 ALLOT
VARIABLE SP-TYP  VARIABLE SP-EXT  VARIABLE SP-STAT  VARIABLE SP-SAW
16 CONSTANT PNMAX
CREATE PN-TY 16 CELLS ALLOT
CREATE PN-PT 16 CELLS ALLOT
CREATE PN-NA 16 CELLS ALLOT
CREATE PN-NU 16 CELLS ALLOT
VARIABLE PN-N
VARIABLE CX-INFN  VARIABLE CX-SLOT
CREATE CX-FN 80 ALLOT
VARIABLE CX-FNU
VARIABLE VT-TYP  VARIABLE VT-PTR  VARIABLE VT-LV  VARIABLE VT-FUN
VARIABLE VT-FP   VARIABLE VT-ARR  VARIABLE VT-SYM  VARIABLE VT-BYTE
VARIABLE VT-ASZ  VARIABLE VT-NAMU
CREATE VT-NAM 128 ALLOT
VARIABLE LTYP  VARIABLE LPTR  VARIABLE LFP  VARIABLE LBYTE
VARIABLE CX-AOP  VARIABLE CX-NARGS  VARIABLE CX-STR#
CREATE CX-LKIND 8 CELLS ALLOT
CREATE CX-LLAB 8 CELLS ALLOT
CREATE CX-LCTR 8 CELLS ALLOT
VARIABLE CX-LVL
128 CONSTANT CX-DMAX
CREATE CX-DSTK CX-DMAX CELLS ALLOT
VARIABLE CX-DSP
VARIABLE CX-SCOPEP
CREATE CX-SCOPES 32 CELLS ALLOT
32 CONSTANT CX-CMAX
CREATE CX-CVAL 32 CELLS ALLOT
CREATE CX-CKND 32 CELLS ALLOT
VARIABLE CX-NCASE  VARIABLE CX-NIF  VARIABLE CX-DEFID  VARIABLE CX-HASDEF
VARIABLE SV-SRC VARIABLE SV-LEN VARIABLE SV-CP VARIABLE SV-LN VARIABLE SV-BOL
VARIABLE SV-TK VARIABLE SV-TA VARIABLE SV-TU VARIABLE SV-TN VARIABLE SV-TP
VARIABLE SV-PP
VARIABLE CX-EMDEFER  VARIABLE CX-FNSYM  VARIABLE CX-MARK
CREATE CX-HA 16 CELLS ALLOT
CREATE CX-HU 16 CELLS ALLOT
VARIABLE CX-HP
VARIABLE CX-PD
CREATE CX-PS 40 CELLS ALLOT

: CX-DPUSH ( n -- )
    CX-DSP @ CX-DMAX >= IF S" expression too deep" CX-ERR THEN
    CX-DSP @ CELLS CX-DSTK + !  1 CX-DSP +! ;
: CX-DPOP ( -- n )  -1 CX-DSP +!  CX-DSP @ CELLS CX-DSTK + @ ;
: CX-SPUSH ( n -- )  CX-SCOPEP @ CELLS CX-SCOPES + !  1 CX-SCOPEP +! ;
: CX-SPOP ( -- n )  -1 CX-SCOPEP +!  CX-SCOPEP @ CELLS CX-SCOPES + @ ;
\ #define is file-scope. Drop locals and params, keep constants.
: CX-KEEPSCOPE ( old -- )
    DUP H-A !
    BEGIN DUP #SYMS @ < WHILE
        DUP SYMKIND 1 = IF
            DUP H-A @ <> IF
                DUP 16 * CELLS SYMS +
                H-A @ 16 * CELLS SYMS +
                16 CELLS MOVE
            THEN
            1 H-A +!
        THEN
        1+
    REPEAT DROP
    H-A @ #SYMS ! ;
: CX-HPUSH ( a u -- )
    CX-HP @ CELLS CX-HU + !
    CX-HP @ CELLS CX-HA + !
    1 CX-HP +! ;
: CX-HPOP ( -- a u )
    -1 CX-HP +!
    CX-HP @ CELLS CX-HA + @
    CX-HP @ CELLS CX-HU + @ ;

: CX-LEXSAVE ( -- )
    CX-SRC @ SV-SRC !  CX-LEN @ SV-LEN !  CX-CP @ SV-CP !
    CX-LN @ SV-LN !  CX-BOL @ SV-BOL !  CX-TK @ SV-TK !
    CX-TA @ SV-TA !  CX-TU @ SV-TU !  CX-TN @ SV-TN !
    CX-TP @ SV-TP !  CX-PP @ SV-PP ! ;
: CX-LEXRESTORE ( -- )
    SV-SRC @ CX-SRC !  SV-LEN @ CX-LEN !  SV-CP @ CX-CP !
    SV-LN @ CX-LN !  SV-BOL @ CX-BOL !  SV-TK @ CX-TK !
    SV-TA @ CX-TA !  SV-TU @ CX-TU !  SV-TN @ CX-TN !
    SV-TP @ CX-TP !  SV-PP @ CX-PP ! ;

: CX-CF ( a u -- )  S" CF-" CX-TYPE CX-UNAME BL CX-CH ;
: CX-CG ( a u -- )  S" CG-" CX-TYPE CX-UNAME BL CX-CH ;
: CX-CGS ( a u -- )
    S" CG-" CX-TYPE CX-FN CX-FNU @ CX-UNAME [CHAR] - CX-CH CX-UNAME BL CX-CH ;
: CX-MAIN-TYPE ( a u -- )
    CX-SINK @ CX-SV !  0 CX-SINK !  CX-TYPE  CX-SV @ CX-SINK ! ;
: CX-DEFER-NAME ( a u -- )
    S" DEFER " CX-MAIN-TYPE
    CX-SINK @ CX-SV !  0 CX-SINK !  CX-CF CX-CR  CX-SV @ CX-SINK ! ;
: CX-LIT ( n -- )
    CX-NUM S" C16 " CX-TYPE
    0 VT-LV ! 0 VT-PTR ! 0 VT-FUN ! 0 VT-FP ! 0 VT-TYP ! 0 VT-ARR ! 0 VT-BYTE ! ;

DEFER CX-ASFUNC
: CX-RVAL ( -- )
    VT-FUN @ 3 = IF CX-ASFUNC THEN
    VT-FUN @ 1 = IF
        S" ['] " CX-TYPE VT-NAM VT-NAMU @ CX-CF BL CX-CH
        0 VT-FUN ! 0 VT-LV ! 1 VT-PTR ! 0 VT-FP !
    THEN
    VT-LV @ IF
        VT-PTR @ VT-FP @ OR IF S" @ " CX-TYPE ELSE
        VT-BYTE @ IF S" C@ C8 " CX-TYPE ELSE
        VT-TYP @ IF S" @ C8 " CX-TYPE ELSE S" @ C16 " CX-TYPE
        THEN THEN THEN
        0 VT-LV !
    THEN ;

: CX-STORE ( -- )
    VT-PTR @ VT-FP @ OR IF S" TUCK SWAP ! " CX-TYPE ELSE
    VT-BYTE @ IF S" C8 TUCK SWAP C! " CX-TYPE ELSE
    VT-TYP @ IF S" C8 TUCK SWAP ! " CX-TYPE ELSE S" C16 TUCK SWAP ! " CX-TYPE
    THEN THEN THEN
    0 VT-LV ! 0 VT-FUN ! 0 VT-BYTE ! ;

CREATE CX-SSTK 8 CELLS ALLOT
VARIABLE CX-SSP
: CX-HOIST-ON ( -- )
    CX-SINK @ CX-SSP @ CELLS CX-SSTK + !
    1 CX-SSP +!
    CX-INFN @ IF 4 ELSE 0 THEN CX-SINK ! ;
: CX-HOIST-OFF ( -- )
    -1 CX-SSP +!
    CX-SSP @ CELLS CX-SSTK + @ CX-SINK ! ;

: CX-STREMIT ( a u -- )
    H-U ! H-A !
    CX-STR# @ H-D !
    1 CX-STR# +!
    CX-HOIST-ON
    S" CREATE CS-" CX-TYPE H-D @ CX-NUM CX-CR
    0 BEGIN DUP H-U @ 1- < WHILE
        DUP H-A @ + C@ CX-NUM S" C, " CX-TYPE 1+
    REPEAT DROP
    S" 0 C," CX-TYPE CX-CR
    CX-HOIST-OFF
    S" CS-" CX-TYPE H-D @ CX-NUM
    1 VT-PTR ! 0 VT-LV ! 1 VT-TYP ! 0 VT-FUN ! 0 VT-FP ! 0 VT-BYTE ! 0 VT-ARR ! ;

DEFER CX-EXPR
DEFER CX-ASSIGN
DEFER CX-UNARY
DEFER CX-STMT
DEFER CX-BIN

: CX-OPPREC ( -- n )
    CX-TK @ -6 = IF 1 ELSE
    CX-TK @ -5 = IF 2 ELSE
    CX-TK @ [CHAR] | = IF 3 ELSE
    CX-TK @ [CHAR] ^ = IF 4 ELSE
    CX-TK @ [CHAR] & = IF 5 ELSE
    CX-TK @ -1 = CX-TK @ -2 = OR IF 6 ELSE
    CX-TK @ [CHAR] < = CX-TK @ [CHAR] > = OR
        CX-TK @ -3 = OR CX-TK @ -4 = OR IF 7 ELSE
    CX-TK @ -7 = CX-TK @ -8 = OR IF 8 ELSE
    CX-TK @ [CHAR] + = CX-TK @ [CHAR] - = OR IF 9 ELSE
    CX-TK @ [CHAR] * = CX-TK @ [CHAR] / = OR CX-TK @ [CHAR] % = OR IF 10 ELSE
    0 THEN THEN THEN THEN THEN THEN THEN THEN THEN THEN ;

: CX-PREC ( prec -- )
    CX-PD @ CELLS CX-PS + !  1 CX-PD +!
    CX-UNARY
    BEGIN
        CX-OPPREC DUP
        CX-PD @ 1- CELLS CX-PS + @
        >= SWAP 0<> AND
        IF CX-BIN 0 ELSE 1 THEN
    UNTIL
    -1 CX-PD +! ;

\ A nested operator must not overwrite the outer operator or the
\ left-hand type that an assignment still needs after this returns.
: CX-BSAVE ( -- )
    CX-AOP @ CX-DPUSH
    LTYP @ CX-DPUSH
    LPTR @ CX-DPUSH
    LFP @ CX-DPUSH
    LBYTE @ CX-DPUSH ;
: CX-BREST ( -- )
    CX-DPOP LBYTE !
    CX-DPOP LFP !
    CX-DPOP LPTR !
    CX-DPOP LTYP !
    CX-DPOP CX-AOP ! ;

: (CX-BIN) ( -- )
    CX-BSAVE
    CX-TK @ CX-AOP !
    CX-RVAL
    VT-TYP @ LTYP !  VT-PTR @ LPTR !  VT-FP @ LFP !
    CX-BSAVE
    CX-AOP @ -5 = IF
        CX-OPPREC 1+ CX-DPUSH
        CX-NEXT S" DUP IF DROP " CX-TYPE
        CX-DPOP CX-PREC
        CX-RVAL S" THEN CBOOL " CX-TYPE
        CX-BREST
        0 VT-PTR ! 0 VT-TYP !
    ELSE CX-AOP @ -6 = IF
        CX-OPPREC 1+ CX-DPUSH
        CX-NEXT S" DUP 0= IF DROP " CX-TYPE
        CX-DPOP CX-PREC
        CX-RVAL S" THEN CBOOL " CX-TYPE
        CX-BREST
        0 VT-PTR ! 0 VT-TYP !
    ELSE
        CX-OPPREC 1+ CX-DPUSH
        CX-NEXT
        CX-DPOP CX-PREC
        CX-RVAL
        CX-BREST
        CX-AOP @ [CHAR] + = IF
            LPTR @ VT-PTR @ 0= AND IF
                LTYP @ 0= IF S" CELLS " CX-TYPE THEN
                S" + " CX-TYPE  LTYP @ VT-TYP !  1 VT-PTR !
            ELSE VT-PTR @ LPTR @ 0= AND IF
                S" SWAP " CX-TYPE
                VT-TYP @ 0= IF S" CELLS " CX-TYPE THEN
                S" + " CX-TYPE  1 VT-PTR !
            ELSE S" C+ " CX-TYPE  0 VT-PTR ! 0 VT-TYP ! THEN THEN
        ELSE CX-AOP @ [CHAR] - = IF
            LPTR @ VT-PTR @ AND IF
                S" - " CX-TYPE
                LTYP @ 0= IF S" 1 CELLS / " CX-TYPE THEN
                S" C16 " CX-TYPE  0 VT-PTR ! 0 VT-TYP !
            ELSE LPTR @ IF
                LTYP @ 0= IF S" CELLS " CX-TYPE THEN
                S" - " CX-TYPE  LTYP @ VT-TYP !  1 VT-PTR !
            ELSE S" C- " CX-TYPE  0 VT-PTR ! 0 VT-TYP ! THEN THEN
        ELSE CX-AOP @ [CHAR] * = IF S" C* " CX-TYPE 0 VT-PTR ! 0 VT-TYP !
        ELSE CX-AOP @ [CHAR] / = IF S" C/ " CX-TYPE 0 VT-PTR ! 0 VT-TYP !
        ELSE CX-AOP @ [CHAR] % = IF S" CMOD " CX-TYPE 0 VT-PTR ! 0 VT-TYP !
        ELSE CX-AOP @ -7 = IF S" CSHL " CX-TYPE 0 VT-PTR ! 0 VT-TYP !
        ELSE CX-AOP @ -8 = IF S" CSHR " CX-TYPE 0 VT-PTR ! 0 VT-TYP !
        ELSE CX-AOP @ [CHAR] & = IF S" CAND " CX-TYPE 0 VT-PTR ! 0 VT-TYP !
        ELSE CX-AOP @ [CHAR] | = IF S" COR " CX-TYPE 0 VT-PTR ! 0 VT-TYP !
        ELSE CX-AOP @ [CHAR] ^ = IF S" CXOR " CX-TYPE 0 VT-PTR ! 0 VT-TYP !
        ELSE CX-AOP @ -1 = IF S" CEQ " CX-TYPE 0 VT-PTR ! 0 VT-TYP !
        ELSE CX-AOP @ -2 = IF S" CNE " CX-TYPE 0 VT-PTR ! 0 VT-TYP !
        ELSE CX-AOP @ [CHAR] < = IF S" CLT " CX-TYPE 0 VT-PTR ! 0 VT-TYP !
        ELSE CX-AOP @ [CHAR] > = IF S" CGT " CX-TYPE 0 VT-PTR ! 0 VT-TYP !
        ELSE CX-AOP @ -3 = IF S" CLE " CX-TYPE 0 VT-PTR ! 0 VT-TYP !
        ELSE CX-AOP @ -4 = IF S" CGE " CX-TYPE 0 VT-PTR ! 0 VT-TYP !
        ELSE S" bad operator" CX-ERR
        THEN THEN THEN THEN THEN THEN THEN THEN THEN THEN THEN THEN THEN THEN THEN THEN
    THEN THEN
    0 VT-LV ! 0 VT-FUN ! 0 VT-BYTE ! 0 VT-FP !
    CX-BREST ;
' (CX-BIN) IS CX-BIN

: CX-COPYTOK ( -- )
    CX-TA @ VT-NAM CX-TU @ MOVE  CX-TU @ VT-NAMU ! ;

: CX-IMPLICIT ( a u -- index )
    2DUP CX-RT? IF
        SYMAD
    ELSE
        2DUP CX-DEFER-NAME SYMAD
    THEN
    DUP >R
    3 2 R@ S!
    0 3 R@ S!
    0 4 R@ S!
    1 9 R@ S!
    R> ;

: CX-VARREF ( i -- )
    DUP VT-SYM !
    DUP SYMARR DUP VT-ASZ !  0<> IF
        DUP SYMSTO 2 = IF
            SYMSLOT CX-NUM S" CSLOT@ " CX-TYPE
        ELSE DUP SYMSTO 4 = IF
            SNAME CX-CGS
        ELSE
            SNAME CX-CG
        THEN THEN
        1 VT-PTR ! 0 VT-LV ! 0 VT-FUN ! 0 VT-FP ! 0 VT-BYTE !
        VT-SYM @ SYMTYP VT-TYP !
        VT-ASZ @ VT-ARR !
    ELSE
        DUP SYMSTO DUP 2 = SWAP 1 = OR IF
            SYMSLOT CX-NUM S" CSLOTA " CX-TYPE
        ELSE DUP SYMSTO 4 = IF
            SNAME CX-CGS
        ELSE
            SNAME CX-CG
        THEN THEN
        1 VT-LV !
        VT-SYM @ SYMTYP VT-TYP !
        VT-SYM @ SYMPTR VT-PTR !
        VT-SYM @ SYMFP VT-FP !
        0 VT-BYTE ! 0 VT-FUN ! 0 VT-ARR ! 0 VT-ASZ !
    THEN ;

: CX-PRIMID ( -- )
    CX-TA @ CX-TU @ SYMFIND DUP VT-SYM !
    0< IF
        CX-COPYTOK  3 VT-FUN !  0 VT-LV ! 0 VT-PTR ! 0 VT-BYTE ! 0 VT-FP !
        0 VT-ARR ! 0 VT-ASZ ! 0 VT-TYP !
        CX-NEXT
    ELSE VT-SYM @ SYMKIND 1 = IF
        VT-SYM @ SYMVAL CX-LIT CX-NEXT
    ELSE VT-SYM @ SYMKIND 3 = IF
        VT-SYM @ SNAME DUP VT-NAMU ! VT-NAM SWAP MOVE
        1 VT-FUN ! 0 VT-LV ! 0 VT-PTR ! 0 VT-BYTE ! 0 VT-FP !
        CX-NEXT
    ELSE
        VT-SYM @ CX-VARREF CX-NEXT
    THEN THEN THEN ;

: CX-CLRVT ( -- )
    0 VT-LV ! 0 VT-PTR ! 0 VT-FUN ! 0 VT-FP !
    0 VT-BYTE ! 0 VT-TYP ! 0 VT-ARR ! 0 VT-ASZ ! ;

: K! ( k d -- )  CELLS CX-LKIND + ! ;
: K@ ( d -- k )  CELLS CX-LKIND + @ ;
: LAB! ( n d -- )  CELLS CX-LLAB + ! ;
: LAB@ ( d -- n )  CELLS CX-LLAB + @ ;
: CX-DHERE ( -- n )  CX-DSP @ 1- CELLS CX-DSTK + @ ;

VARIABLE CX-GI
: CX-GUARD ( -- )
    S" CRET?@ 0= " CX-TYPE
    0 CX-GI !
    BEGIN CX-GI @ CX-LVL @ < WHILE
        S" " CX-TYPE
        CX-GI @ CX-NUM S" CLB@ 0= AND " CX-TYPE
        CX-GI @ K@ 1 = IF
            CX-GI @ CX-NUM S" CLC@ 0= AND " CX-TYPE
        THEN
        CX-GI @ K@ 2 = IF
            CX-GI @ CX-NUM S" CSW@ " CX-TYPE
            CX-GI @ LAB@ CX-NUM S" <= AND " CX-TYPE
        THEN
        1 CX-GI +!
    REPEAT ;
: CX-GIF ( -- )  CX-GUARD S" IF " CX-TYPE ;
: CX-GTHEN ( -- )  S" THEN " CX-TYPE ;

CREATE SV-NAME 128 ALLOT
VARIABLE SV-NU  VARIABLE SV-PTR  VARIABLE SV-ARR
VARIABLE SV-FP  VARIABLE SV-FUN  VARIABLE SV-TYP
VARIABLE SV-EXT VARIABLE SV-STAT
VARIABLE AP-TYP VARIABLE AP-EXT VARIABLE AP-STAT
VARIABLE SZ-TYP VARIABLE SZ-PTR VARIABLE SZ-ARR
VARIABLE CX-NEW VARIABLE CX-LSLOT VARIABLE CX-STOR
VARIABLE CX-FID VARIABLE CX-RTYP
VARIABLE CX-INPARM VARIABLE CX-DEPTH VARIABLE CX-DID
VARIABLE T-TYP  VARIABLE T-PTR
VARIABLE B-A    VARIABLE B-U    VARIABLE B-I
CREATE CX-INB 1024 ALLOT
VARIABLE CX-INU
CREATE CX-OUTB 1024 ALLOT
VARIABLE CX-OUTU
CREATE CX-E2EB 1024 ALLOT
VARIABLE CX-E2EU

: CX-DSAVE ( -- )
    DNU @ 120 > IF S" name too long" CX-ERR THEN
    DNAM SV-NAME DNU @ MOVE
    DNU @ SV-NU !
    DPTR @ SV-PTR !
    DARR @ SV-ARR !
    DFP @ SV-FP !
    DFUN @ SV-FUN !
    SP-TYP @ SV-TYP ! ;
: CX-DRESTORE ( -- )
    SV-NAME DNAM SV-NU @ MOVE
    SV-NU @ DNU !
    SV-PTR @ DPTR !
    SV-ARR @ DARR !
    SV-FP @ DFP !
    SV-FUN @ DFUN !
    SV-TYP @ SP-TYP ! ;

: CX-ISSPEC? ( -- f )
    S" int" CX-ID       S" char" CX-ID OR
    S" extern" CX-ID OR S" static" CX-ID OR
    S" _fastcall" CX-ID OR
    S" unsigned" CX-ID OR S" const" CX-ID OR
    S" signed" CX-ID OR   S" volatile" CX-ID OR
    S" auto" CX-ID OR     S" register" CX-ID OR ;

: CX-SPECS ( -- )
    BEGIN
        S" int" CX-ID IF 0 SP-TYP ! 1 SP-SAW ! CX-NEXT 0 ELSE
        S" char" CX-ID IF 1 SP-TYP ! 1 SP-SAW ! CX-NEXT 0 ELSE
        S" extern" CX-ID IF 1 SP-EXT ! CX-NEXT 0 ELSE
        S" static" CX-ID IF 1 SP-STAT ! CX-NEXT 0 ELSE
        S" _fastcall" CX-ID IF CX-NEXT 0 ELSE
        S" unsigned" CX-ID IF CX-NEXT 0 ELSE
        S" const" CX-ID IF CX-NEXT 0 ELSE
        S" signed" CX-ID IF CX-NEXT 0 ELSE
        S" volatile" CX-ID IF CX-NEXT 0 ELSE
        S" auto" CX-ID IF CX-NEXT 0 ELSE
        S" register" CX-ID IF CX-NEXT 0 ELSE
        1
        THEN THEN THEN THEN THEN THEN THEN THEN THEN THEN THEN
    UNTIL ;

: CX-SKIPPARENS ( -- )
    1 CX-DEPTH !
    CX-NEXT
    BEGIN CX-DEPTH @ WHILE
        CX-TK @ 0= IF S" unclosed paren" CX-ERR THEN
        CX-TK @ [CHAR] ( = IF 1 CX-DEPTH +! THEN
        CX-TK @ [CHAR] ) = IF -1 CX-DEPTH +! THEN
        CX-NEXT
    REPEAT ;

: CX-ENAME ( a u -- )
    CX-STOR @ 4 = IF CX-CGS ELSE CX-CG THEN ;

: CX-BYTES ( a u -- )
    B-U ! B-A !
    0 B-I !
    BEGIN B-I @ B-U @ < WHILE
        B-A @ B-I @ + C@ CX-NUM S" C, " CX-TYPE
        1 B-I +!
    REPEAT ;

\ ---------- primaries, calls, inc/dec ----------

: CX-INDEX ( -- )
    VT-PTR @ VT-ASZ @ 0> OR 0= IF S" not a pointer" CX-ERR THEN
    CX-BSAVE
    VT-TYP @ LTYP !
    VT-PTR @ LPTR !
    CX-BSAVE
    CX-RVAL
    CX-NEXT
    CX-EXPR CX-RVAL
    [CHAR] ] CX-EXPECT
    CX-BREST
    LTYP @ 0= IF S" CELLS " CX-TYPE THEN
    S" + " CX-TYPE
    1 VT-LV ! 0 VT-PTR ! 0 VT-FUN ! 0 VT-FP !
    LTYP @ VT-TYP !
    LTYP @ VT-BYTE !
    0 VT-ARR ! 0 VT-ASZ !
    CX-BREST ;

: CX-PFKIND ( a u -- a u n )
    2DUP CX-UPPER
    CX-UP CX-UL @ S" PRINTF" CXS= IF 1 ELSE
    CX-UP CX-UL @ S" SPRINTF" CXS= IF 2 ELSE
    CX-UP CX-UL @ S" FPRINTF" CXS= IF 3 ELSE
    0 THEN THEN THEN ;

: CX-CALL ( -- )
    VT-FUN @ 3 = IF
        VT-NAM VT-NAMU @ CX-IMPLICIT DROP
        1 VT-FUN !
    THEN
    VT-FP @ VT-FUN @ 0= AND IF
        CX-RVAL 2
    ELSE VT-FUN @ 2 = IF
        2
    ELSE VT-FUN @ 1 = IF
        1
    ELSE
        S" not a function" CX-ERR 0
    THEN THEN THEN
    DUP 1 = IF VT-NAM VT-NAMU @ CX-HOLD CX-HPUSH THEN
    DUP 2 = IF S" >R " CX-TYPE THEN
    CX-NARGS @ CX-DPUSH
    CX-DPUSH
    0 CX-NARGS !
    CX-NEXT
    BEGIN CX-TK @ [CHAR] ) <> WHILE
        CX-TK @ 0= IF S" unclosed call" CX-ERR THEN
        CX-ASSIGN CX-RVAL
        1 CX-NARGS +!
        CX-TK @ [CHAR] , = IF CX-NEXT THEN
    REPEAT
    CX-NEXT
    CX-DPOP CX-I !
    CX-I @ 2 = IF
        S" R> EXECUTE " CX-TYPE
    ELSE
        CX-HPOP OVER B-A !
        CX-PFKIND
        DUP IF
            CX-F !
            2DROP
            CX-NARGS @ CX-NUM
            CX-F @ 1 = IF S" CF-PRINTF " ELSE
            CX-F @ 2 = IF S" CF-SPRINTF " ELSE
            S" CF-FPRINTF "
            THEN THEN CX-TYPE
        ELSE
            DROP CX-CF BL CX-CH
        THEN
        B-A @ FREE DROP
    THEN
    CX-DPOP CX-NARGS !
    CX-CLRVT ;

: CX-PRIMARY ( -- )
    CX-TK @ 2 = IF CX-TN @ CX-LIT CX-NEXT ELSE
    CX-TK @ 4 = IF CX-TN @ CX-LIT CX-NEXT ELSE
    CX-TK @ 3 = IF CX-TA @ CX-TU @ CX-STREMIT CX-NEXT ELSE
    CX-TK @ 1 = IF CX-PRIMID ELSE
    CX-TK @ [CHAR] ( = IF
        CX-NEXT CX-EXPR [CHAR] ) CX-EXPECT
    ELSE S" bad expression" CX-ERR
    THEN THEN THEN THEN THEN ;

: CX-POSTOP ( inc? -- )
    CX-NEXT
    VT-LV @ 0= IF DROP S" not an lvalue" CX-ERR THEN
    VT-PTR @ IF
        VT-TYP @ 0= IF
            IF S" DUP @ SWAP DUP @ CELL+ SWAP ! " ELSE
               S" DUP @ SWAP DUP @ 1 CELLS - SWAP ! " THEN
        ELSE
            IF S" DUP @ SWAP DUP @ 1+ SWAP ! " ELSE
               S" DUP @ SWAP DUP @ 1- SWAP ! " THEN
        THEN
    ELSE VT-BYTE @ IF
        IF S" DUP C@ C8 SWAP DUP C@ C8 1 C+ SWAP C! " ELSE
           S" DUP C@ C8 SWAP DUP C@ C8 1 C- SWAP C! " THEN
    ELSE VT-TYP @ IF
        IF S" DUP @ C8 SWAP DUP @ C8 1 C+ SWAP ! " ELSE
           S" DUP @ C8 SWAP DUP @ C8 1 C- SWAP ! " THEN
    ELSE
        IF S" DUP @ C16 SWAP DUP @ C16 1 C+ SWAP ! " ELSE
           S" DUP @ C16 SWAP DUP @ C16 1 C- SWAP ! " THEN
    THEN THEN THEN
    CX-TYPE
    0 VT-LV ! 0 VT-BYTE ! 0 VT-FUN ! ;

: CX-POST ( -- )
    CX-PRIMARY
    BEGIN
        CX-TK @ [CHAR] [ = IF CX-INDEX 0 ELSE
        CX-TK @ [CHAR] ( = IF CX-CALL 0 ELSE
        CX-TK @ -9 = IF 1 CX-POSTOP 0 ELSE
        CX-TK @ -10 = IF 0 CX-POSTOP 0 ELSE
        1 THEN THEN THEN THEN
    UNTIL ;

: CX-PREINC ( inc? -- )
    VT-LV @ 0= IF DROP S" not an lvalue" CX-ERR THEN
    VT-PTR @ IF
        VT-TYP @ 0= IF
            IF S" DUP @ CELL+ TUCK SWAP ! " ELSE
               S" DUP @ 1 CELLS - TUCK SWAP ! " THEN
        ELSE
            IF S" DUP @ 1+ TUCK SWAP ! " ELSE
               S" DUP @ 1- TUCK SWAP ! " THEN
        THEN
    ELSE VT-BYTE @ IF
        IF S" DUP C@ C8 1 C+ TUCK SWAP C! " ELSE
           S" DUP C@ C8 1 C- TUCK SWAP C! " THEN
    ELSE VT-TYP @ IF
        IF S" DUP @ C8 1 C+ TUCK SWAP ! " ELSE
           S" DUP @ C8 1 C- TUCK SWAP ! " THEN
    ELSE
        IF S" DUP @ C16 1 C+ TUCK SWAP ! " ELSE
           S" DUP @ C16 1 C- TUCK SWAP ! " THEN
    THEN THEN THEN
    CX-TYPE
    0 VT-LV ! 0 VT-BYTE ! 0 VT-FUN ! ;

: CX-DEREF ( -- )
    CX-RVAL
    VT-FP @ IF
        2 VT-FUN ! 0 VT-LV ! 0 VT-PTR ! 0 VT-FP ! 0 VT-BYTE !
    ELSE
        1 VT-LV !
        VT-TYP @ VT-BYTE !
        0 VT-PTR ! 0 VT-FUN ! 0 VT-FP !
    THEN ;

: CX-ADDR ( -- )
    VT-LV @ 0= IF S" not an lvalue" CX-ERR THEN
    0 VT-LV ! 1 VT-PTR ! 0 VT-BYTE ! 0 VT-FUN ! ;

: CX-UMINUS ( -- )
    CX-NEXT
    CX-TK @ 2 = IF
        CX-TN @ NEGATE CX-NUM S" C16 " CX-TYPE
        CX-CLRVT
        CX-NEXT
    ELSE
        CX-UNARY CX-RVAL S" CNEG " CX-TYPE
        CX-CLRVT
    THEN ;

: CX-VSIZE ( -- n )
    VT-ASZ @ 0> IF
        VT-ASZ @  VT-TYP @ IF 1 ELSE 2 THEN *
    ELSE VT-PTR @ VT-FP @ OR IF 2
    ELSE VT-TYP @ IF 1 ELSE 2 THEN THEN THEN ;

: CX-ABSSIZE ( -- n )
    0 SP-TYP ! 0 DPTR ! 0 DARR !
    CX-SPECS
    BEGIN CX-TK @ [CHAR] * = WHILE 1 DPTR ! CX-NEXT REPEAT
    CX-TK @ [CHAR] [ = IF
        CX-NEXT
        CX-TK @ [CHAR] ] = IF 0 ELSE CX-CEX THEN DARR !
        [CHAR] ] CX-EXPECT
    THEN
    DPTR @ IF 2 ELSE
    DARR @ 0> IF DARR @ SP-TYP @ IF 1 ELSE 2 THEN * ELSE
    SP-TYP @ IF 1 ELSE 2 THEN THEN THEN ;

: CX-SIZEOF ( -- )
    CX-NEXT
    CX-TK @ [CHAR] ( = IF
        CX-NEXT
        CX-ISSPEC? IF
            SP-TYP @ SZ-TYP !  DPTR @ SZ-PTR !  DARR @ SZ-ARR !
            CX-ABSSIZE
            SZ-TYP @ SP-TYP !  SZ-PTR @ DPTR !  SZ-ARR @ DARR !
            [CHAR] ) CX-EXPECT
        ELSE
            1 CX-NOEMIT !
            CX-EXPR
            0 CX-NOEMIT !
            [CHAR] ) CX-EXPECT
            CX-VSIZE
        THEN
    ELSE
        1 CX-NOEMIT !
        CX-UNARY
        0 CX-NOEMIT !
        CX-VSIZE
    THEN
    CX-LIT ;

: (CX-UNARY) ( -- )
    CX-TK @ -9 = IF CX-NEXT CX-UNARY 1 CX-PREINC ELSE
    CX-TK @ -10 = IF CX-NEXT CX-UNARY 0 CX-PREINC ELSE
    CX-TK @ [CHAR] * = IF CX-NEXT CX-UNARY CX-DEREF ELSE
    CX-TK @ [CHAR] & = IF CX-NEXT CX-UNARY CX-ADDR ELSE
    CX-TK @ [CHAR] ! = IF CX-NEXT CX-UNARY CX-RVAL S" CNOT " CX-TYPE CX-CLRVT ELSE
    CX-TK @ [CHAR] ~ = IF CX-NEXT CX-UNARY CX-RVAL S" CINV " CX-TYPE CX-CLRVT ELSE
    CX-TK @ [CHAR] - = IF CX-UMINUS ELSE
    CX-TK @ [CHAR] + = IF CX-NEXT CX-UNARY CX-RVAL ELSE
    S" sizeof" CX-ID IF CX-SIZEOF ELSE
    CX-POST
    THEN THEN THEN THEN THEN THEN THEN THEN THEN ;

: CX-SAVEVT ( -- )
    VT-TYP @ LTYP !  VT-PTR @ LPTR !
    VT-FP @ LFP !    VT-BYTE @ LBYTE ! ;
: CX-RESTVT ( -- )
    LTYP @ VT-TYP !  LPTR @ VT-PTR !
    LFP @ VT-FP !    LBYTE @ VT-BYTE !
    1 VT-LV ! ;
: CX-FETCHL ( -- )
    LPTR @ LFP @ OR IF S" @ " CX-TYPE ELSE
    LBYTE @ IF S" C@ C8 " CX-TYPE ELSE
    LTYP @ IF S" @ C8 " CX-TYPE ELSE
    S" @ C16 " CX-TYPE THEN THEN THEN ;

: CX-ISASSIGN ( -- f )
    CX-TK @ [CHAR] = =
    CX-TK @ -20 >= CX-TK @ -11 <= AND OR ;

: CX-COMPOUND ( -- )
    CX-AOP @ -11 = IF
        LPTR @ IF LTYP @ 0= IF S" CELLS " CX-TYPE THEN S" + " ELSE S" C+ " THEN
    ELSE CX-AOP @ -12 = IF
        LPTR @ IF LTYP @ 0= IF S" CELLS " CX-TYPE THEN S" - " ELSE S" C- " THEN
    ELSE CX-AOP @ -13 = IF S" C* "
    ELSE CX-AOP @ -14 = IF S" C/ "
    ELSE CX-AOP @ -15 = IF S" CMOD "
    ELSE CX-AOP @ -16 = IF S" CAND "
    ELSE CX-AOP @ -17 = IF S" COR "
    ELSE CX-AOP @ -18 = IF S" CXOR "
    ELSE CX-AOP @ -19 = IF S" CSHL "
    ELSE CX-AOP @ -20 = IF S" CSHR "
    ELSE S" bad assign" CX-ERR S" "
    THEN THEN THEN THEN THEN THEN THEN THEN THEN THEN
    CX-TYPE ;

: CX-TERN ( -- )
    0 CX-PREC
    CX-TK @ [CHAR] ? = IF
        CX-RVAL S" IF " CX-TYPE
        CX-NEXT
        CX-ASSIGN CX-RVAL
        VT-TYP @ T-TYP !  VT-PTR @ T-PTR !
        S" ELSE " CX-TYPE
        [CHAR] : CX-EXPECT
        CX-ASSIGN CX-RVAL
        S" THEN " CX-TYPE
        T-TYP @ VT-TYP !  T-PTR @ VT-PTR !
        0 VT-LV ! 0 VT-FUN ! 0 VT-BYTE ! 0 VT-FP !
    THEN ;

: (CX-ASSIGN) ( -- )
    CX-TERN
    CX-ISASSIGN IF
        VT-LV @ 0= IF S" not an lvalue" CX-ERR THEN
        CX-TK @ CX-AOP !
        CX-AOP @ [CHAR] = = IF
            CX-SAVEVT
            CX-BSAVE
            CX-NEXT
            CX-ASSIGN CX-RVAL
            CX-BREST
            CX-RESTVT CX-STORE
        ELSE
            CX-SAVEVT
            S" DUP " CX-TYPE CX-FETCHL
            CX-BSAVE
            CX-NEXT
            CX-ASSIGN CX-RVAL
            CX-BREST
            CX-COMPOUND
            CX-RESTVT CX-STORE
        THEN
    THEN ;

: (CX-EXPR) ( -- )
    CX-ASSIGN
    BEGIN CX-TK @ [CHAR] , = WHILE
        CX-RVAL S" DROP " CX-TYPE
        CX-NEXT CX-ASSIGN
    REPEAT ;

\ ---------- statements ----------

: CX-DOBREAK ( -- )
    CX-NEXT
    0 CX-F !
    CX-LVL @
    BEGIN DUP 0> CX-F @ 0= AND WHILE
        1-
        DUP K@ DUP 1 = SWAP 2 = OR IF
            S" 1 " CX-TYPE DUP CX-NUM S" CLB! " CX-TYPE
            1 CX-F !
        THEN
    REPEAT DROP
    CX-F @ 0= IF S" break outside loop" CX-ERR THEN ;

: CX-DOCONT ( -- )
    CX-NEXT
    0 CX-F !
    CX-LVL @
    BEGIN DUP 0> CX-F @ 0= AND WHILE
        1-
        DUP K@ 1 = IF
            S" 1 " CX-TYPE DUP CX-NUM S" CLC! " CX-TYPE
            1 CX-F !
        THEN
    REPEAT DROP
    CX-F @ 0= IF S" continue outside loop" CX-ERR THEN ;

: CX-DORETURN ( -- )
    CX-NEXT
    CX-TK @ [CHAR] ; <> IF
        CX-EXPR CX-RVAL S" CRET! " CX-TYPE
    ELSE
        S" 0 CRET! " CX-TYPE
    THEN
    S" 1 CRET?! " CX-TYPE ;

: CX-DOBLOCK ( -- )
    #SYMS @ CX-SPUSH
    CX-NEXT
    BEGIN CX-TK @ [CHAR] } <> WHILE
        CX-TK @ 0= IF S" unclosed block" CX-ERR THEN
        CX-STMT
    REPEAT
    CX-NEXT
    CX-SPOP CX-KEEPSCOPE ;

: CX-DOIF ( -- )
    CX-NEXT
    [CHAR] ( CX-EXPECT
    CX-GIF
    CX-EXPR CX-RVAL
    [CHAR] ) CX-EXPECT
    S" IF " CX-TYPE
    CX-STMT
    S" else" CX-ID IF
        CX-NEXT S" ELSE " CX-TYPE CX-STMT
    THEN
    S" THEN " CX-TYPE
    CX-GTHEN ;

: CX-DOWHILE ( -- )
    CX-NEXT
    [CHAR] ( CX-EXPECT
    CX-GIF
    CX-LVL @ CX-DID !
    1 CX-DID @ K!
    1 CX-LVL +!
    S" 0 " CX-TYPE CX-DID @ CX-NUM S" CLB! BEGIN 0 " CX-TYPE
    CX-DID @ CX-NUM S" CLC! " CX-TYPE
    CX-EXPR CX-RVAL
    S" CRET?@ 0= AND " CX-TYPE
    CX-DID @ CX-NUM S" CLB@ 0= AND WHILE " CX-TYPE
    [CHAR] ) CX-EXPECT
    CX-STMT
    S" REPEAT " CX-TYPE
    -1 CX-LVL +!
    CX-GTHEN ;

: CX-DODO ( -- )
    CX-NEXT
    CX-GIF
    CX-LVL @ CX-DID !
    1 CX-DID @ K!
    1 CX-LVL +!
    S" 0 " CX-TYPE CX-DID @ CX-NUM S" CLB! BEGIN 0 " CX-TYPE
    CX-DID @ CX-NUM S" CLC! " CX-TYPE
    CX-DID @ CX-DPUSH
    CX-STMT
    S" while" CX-ID 0= IF S" expected while" CX-ERR THEN
    CX-NEXT
    [CHAR] ( CX-EXPECT
    CX-EXPR CX-RVAL
    [CHAR] ) CX-EXPECT
    [CHAR] ; CX-EXPECT
    CX-DPOP CX-DID !
    S" 0= CRET?@ OR " CX-TYPE
    CX-DID @ CX-NUM S" CLB@ OR UNTIL " CX-TYPE
    -1 CX-LVL +!
    CX-GTHEN ;

: CX-DOFOR ( -- )
    CX-NEXT
    [CHAR] ( CX-EXPECT
    CX-GIF
    CX-TK @ [CHAR] ; <> IF
        CX-EXPR CX-RVAL S" DROP " CX-TYPE
    THEN
    [CHAR] ; CX-EXPECT
    CX-LVL @ CX-DID !
    1 CX-DID @ K!
    1 CX-LVL +!
    S" 0 " CX-TYPE CX-DID @ CX-NUM S" CLB! BEGIN 0 " CX-TYPE
    CX-DID @ CX-NUM S" CLC! " CX-TYPE
    CX-TK @ [CHAR] ; = IF S" 1 " CX-TYPE ELSE CX-EXPR CX-RVAL THEN
    [CHAR] ; CX-EXPECT
    S" CRET?@ 0= AND " CX-TYPE
    CX-DID @ CX-NUM S" CLB@ 0= AND WHILE " CX-TYPE
    CX-SINK @ CX-DPUSH
    0 CX-SL !
    2 CX-SINK !
    CX-TK @ [CHAR] ) <> IF CX-EXPR CX-RVAL THEN
    [CHAR] ) CX-EXPECT
    CX-STEP CX-SL @ CX-HOLD
    CX-DPOP CX-SINK !
    CX-HPUSH
    CX-DID @ CX-DPUSH
    CX-STMT
    CX-DPOP CX-DID !
    S" CRET?@ 0= " CX-TYPE
    CX-DID @ CX-NUM S" CLB@ 0= AND IF " CX-TYPE
    CX-HPOP DUP IF
        2DUP CX-TYPE DROP FREE DROP
        S" DROP " CX-TYPE
    ELSE DROP THEN
    S" THEN REPEAT " CX-TYPE
    -1 CX-LVL +!
    CX-GTHEN ;

: CX-SCANSW ( -- )
    0 CX-NCASE !  0 CX-HASDEF !  0 CX-DEFID !
    1 CX-DEPTH !
    CX-NEXT
    BEGIN CX-DEPTH @ 0> WHILE
        CX-TK @ 0= IF S" unclosed switch" CX-ERR THEN
        CX-DEPTH @ 1 = S" case" CX-ID AND IF
            CX-NEXT
            CX-NCASE @ 32 >= IF S" too many cases" CX-ERR THEN
            CX-CEX CX-NCASE @ CELLS CX-CVAL + !
            0 CX-NCASE @ CELLS CX-CKND + !
            1 CX-NCASE +!
            [CHAR] : CX-EXPECT
        ELSE CX-DEPTH @ 1 = S" default" CX-ID AND IF
            CX-NEXT
            1 CX-HASDEF !
            CX-NCASE @ 1+ CX-DEFID !
            1 CX-NCASE @ CELLS CX-CKND + !
            1 CX-NCASE +!
            [CHAR] : CX-EXPECT
        ELSE
            CX-TK @ [CHAR] { = IF 1 CX-DEPTH +! THEN
            CX-TK @ [CHAR] } = IF -1 CX-DEPTH +! THEN
            CX-DEPTH @ IF CX-NEXT THEN
        THEN THEN
    REPEAT ;

: CX-DISPATCH ( d -- )
    CX-DID !
    S" 0 " CX-TYPE CX-DID @ CX-NUM S" CLB! " CX-TYPE
    0 CX-NIF !  0 CX-I !
    BEGIN CX-I @ CX-NCASE @ < WHILE
        CX-I @ CELLS CX-CKND + @ 0= IF
            S" DUP " CX-TYPE
            CX-I @ CELLS CX-CVAL + @ CX-NUM
            S" CEQ IF DROP " CX-TYPE
            CX-I @ 1+ CX-NUM
            S" ELSE " CX-TYPE
            1 CX-NIF +!
        THEN
        1 CX-I +!
    REPEAT
    S" DROP " CX-TYPE
    CX-HASDEF @ IF CX-DEFID @ CX-NUM ELSE S" 999 " CX-TYPE THEN
    BEGIN CX-NIF @ WHILE
        S" THEN " CX-TYPE
        -1 CX-NIF +!
    REPEAT
    CX-DID @ CX-NUM S" CSW! " CX-TYPE ;

: CX-DOSWITCH ( -- )
    CX-NEXT
    [CHAR] ( CX-EXPECT
    CX-GIF
    CX-EXPR CX-RVAL
    [CHAR] ) CX-EXPECT
    CX-TK @ [CHAR] { <> IF S" expected {" CX-ERR THEN
    CX-LEXSAVE
    CX-SCANSW
    CX-LEXRESTORE
    CX-LVL @
    DUP 2 SWAP K!
    DUP 0 SWAP LAB!
    DUP CX-DISPATCH
    DUP CX-DPUSH
    DROP
    1 CX-LVL +!
    CX-NEXT
    BEGIN CX-TK @ [CHAR] } <> WHILE
        S" case" CX-ID IF
            CX-NEXT CX-CEX DROP
            CX-DHERE DUP LAB@ 1+ SWAP LAB!
            [CHAR] : CX-EXPECT
        ELSE S" default" CX-ID IF
            CX-NEXT
            CX-DHERE DUP LAB@ 1+ SWAP LAB!
            [CHAR] : CX-EXPECT
        ELSE
            CX-STMT
        THEN THEN
    REPEAT
    CX-NEXT
    CX-DPOP DROP
    -1 CX-LVL +!
    CX-GTHEN ;

\ ---------- declarations ----------

DEFER CX-DECLARATOR

: CX-ANSIPARAM ( -- )
    SP-TYP @ AP-TYP !
    SP-EXT @ AP-EXT !
    SP-STAT @ AP-STAT !
    0 SP-EXT ! 0 SP-STAT ! 0 SP-TYP ! 0 SP-SAW !
    CX-SPECS
    1 CX-INPARM !
    CX-DECLARATOR
    0 CX-INPARM !
    PN-N @ 16 >= IF S" too many parameters" CX-ERR THEN
    DNAM DNU @ N,
    PN-N @ CELLS PN-NU + !
    PN-N @ CELLS PN-NA + !
    SP-TYP @ PN-N @ CELLS PN-TY + !
    DPTR @ PN-N @ CELLS PN-PT + !
    1 PN-N +!
    AP-TYP @ SP-TYP !
    AP-EXT @ SP-EXT !
    AP-STAT @ SP-STAT ! ;

: CX-PARSEPARAMS ( -- )
    CX-NEXT
    0 PN-N !
    CX-TK @ [CHAR] ) = IF CX-NEXT ELSE
        CX-TK @ 1 = CX-ISSPEC? 0= AND IF
            BEGIN
                CX-TK @ 1 <> IF S" bad parameter" CX-ERR THEN
                PN-N @ 16 >= IF S" too many parameters" CX-ERR THEN
                CX-TA @ CX-TU @ N,
                PN-N @ CELLS PN-NU + !
                PN-N @ CELLS PN-NA + !
                0 PN-N @ CELLS PN-TY + !
                0 PN-N @ CELLS PN-PT + !
                1 PN-N +!
                CX-NEXT
                CX-TK @ [CHAR] , = IF CX-NEXT 0 ELSE
                    [CHAR] ) CX-EXPECT 1
                THEN
            UNTIL
        ELSE
            BEGIN
                CX-ANSIPARAM
                CX-TK @ [CHAR] , = IF CX-NEXT 0 ELSE
                    [CHAR] ) CX-EXPECT 1
                THEN
            UNTIL
        THEN
    THEN ;

: (CX-DECLARATOR) ( -- )
    0 DPTR ! 0 DARR ! 0 DFUN ! 0 DFP ! 0 DNU !
    BEGIN CX-TK @ [CHAR] * = WHILE 1 DPTR ! CX-NEXT REPEAT
    CX-TK @ [CHAR] ( = IF
        CX-NEXT
        BEGIN CX-TK @ [CHAR] * = WHILE 1 DPTR ! CX-NEXT REPEAT
        CX-TK @ 1 <> IF S" expected name" CX-ERR THEN
        CX-TA @ DNAM CX-TU @ MOVE  CX-TU @ DNU !
        CX-NEXT
        [CHAR] ) CX-EXPECT
        CX-TK @ [CHAR] ( = IF 1 DFP ! CX-SKIPPARENS THEN
    ELSE
        CX-TK @ 1 <> IF S" expected name" CX-ERR THEN
        CX-TA @ DNAM CX-TU @ MOVE  CX-TU @ DNU !
        CX-NEXT
    THEN
    BEGIN CX-TK @ [CHAR] [ = WHILE
        CX-NEXT
        CX-TK @ [CHAR] ] = IF -1 DARR ! ELSE CX-CEX DARR ! THEN
        [CHAR] ] CX-EXPECT
    REPEAT
    CX-TK @ [CHAR] ( = CX-INPARM @ 0= AND DFP @ 0= AND IF
        CX-DSAVE
        CX-PARSEPARAMS
        CX-DRESTORE
        1 DFUN !
        DNAM CX-FN DNU @ MOVE
        DNU @ CX-FNU !
    THEN
    CX-TK @ -13 = IF
        CX-NEXT CX-CEX DROP
    THEN ;

: CX-KRFIX ( -- )
    0 CX-I !  0 CX-F !
    BEGIN CX-I @ PN-N @ < CX-F @ 0= AND WHILE
        DNAM DNU @
        CX-I @ CELLS PN-NA + @
        CX-I @ CELLS PN-NU + @
        CXS= IF
            SP-TYP @ CX-I @ CELLS PN-TY + !
            DPTR @ CX-I @ CELLS PN-PT + !
            1 CX-F !
        THEN
        1 CX-I +!
    REPEAT
    CX-F @ 0= IF S" unknown parameter" CX-ERR THEN ;

: CX-KRTYPES ( -- )
    SP-TYP @ AP-TYP !
    BEGIN CX-ISSPEC? WHILE
        0 SP-EXT ! 0 SP-STAT ! 0 SP-SAW !
        CX-SPECS
        BEGIN
            1 CX-INPARM !
            CX-DECLARATOR
            0 CX-INPARM !
            CX-KRFIX
            CX-TK @ [CHAR] , = IF CX-NEXT 0 ELSE
                [CHAR] ; CX-EXPECT 1
            THEN
        UNTIL
    REPEAT
    AP-TYP @ SP-TYP ! ;

: CX-FUNSYM ( -- )
    CX-FN CX-FNU @ SYMFIND
    DUP 0< IF DROP CX-FN CX-FNU @ SYMAD THEN
    DUP >R
    3 2 R@ S!
    SP-TYP @ 3 R@ S!
    DPTR @ 4 R@ S!
    0 5 R@ S!
    0 6 R@ S!
    PN-N @ 12 R@ S!
    9 R@ S@ 0= IF
        CX-FN CX-FNU @ CX-RT? 0= IF
            CX-FN CX-FNU @ CX-DEFER-NAME
        THEN
        1 9 R@ S!
    THEN
    R> DROP DROP ;

: CX-ADDPARAMS ( -- )
    0 CX-F !
    BEGIN CX-F @ PN-N @ < WHILE
        CX-F @ CELLS PN-NA + @
        CX-F @ CELLS PN-NU + @
        SYMAD DUP >R
        2 2 R@ S!
        CX-F @ CELLS PN-TY + @ 3 R@ S!
        CX-F @ CELLS PN-PT + @ 4 R@ S!
        0 5 R@ S!
        1 6 R@ S!
        CX-F @ 7 R@ S!
        R> DROP DROP
        1 CX-F +!
    REPEAT ;

: CX-EMITPARAMS ( -- )
    PN-N @
    BEGIN 1- DUP 0< 0= WHILE
        DUP CELLS PN-PT + @ 0=
        OVER CELLS PN-TY + @ 1 = AND IF
            S" C8 " CX-TYPE DUP CX-NUM S" CSLOTA C! " CX-TYPE
        ELSE
            DUP CX-NUM S" CSLOT! " CX-TYPE
        THEN
    REPEAT DROP ;

: CX-ADDVAR ( slot -- )
    CX-LSLOT !
    DNAM DNU @ SYMFIND
    DUP 0< IF DROP DNAM DNU @ SYMAD THEN
    DUP >R
    2 2 R@ S!
    SP-TYP @ 3 R@ S!
    DPTR @ 4 R@ S!
    DARR @ 5 R@ S!
    CX-STOR @ 6 R@ S!
    DFP @ 11 R@ S!
    CX-LSLOT @ 7 R> S! DROP ;

: CX-EMITSCALAR ( -- )
    S" VARIABLE " CX-TYPE DNAM DNU @ CX-ENAME CX-CR ;

: CX-EMITARR ( -- )
    DARR @ 0< IF S" unsized array" CX-ERR THEN
    S" CREATE " CX-TYPE DNAM DNU @ CX-ENAME CX-CR
    DARR @ CX-NUM
    SP-TYP @ 0= IF S" CELLS " CX-TYPE THEN
    S" ALLOT" CX-TYPE CX-CR
    DNAM DNU @ CX-ENAME BL CX-CH
    DARR @ CX-NUM
    SP-TYP @ 0= IF S" CELLS " CX-TYPE THEN
    S" ERASE" CX-TYPE CX-CR ;

: CX-EMITLOCALARR ( -- )
    DARR @ 0< IF S" unsized array" CX-ERR THEN
    DARR @ CX-NUM
    SP-TYP @ 0= IF S" CELLS " CX-TYPE THEN
    S" CALLOC " CX-TYPE
    CX-LSLOT @ CX-NUM S" CSLOT! " CX-TYPE ;

: CX-INITSTR ( -- )
    S" CREATE " CX-TYPE DNAM DNU @ CX-ENAME CX-CR
    CX-TA @ CX-TU @ 1- CX-BYTES
    S" 0 C," CX-TYPE CX-CR
    DARR @ CX-TU @ > IF
        CX-TU @
        BEGIN DUP DARR @ < WHILE
            S" 0 C, " CX-TYPE 1+
        REPEAT DROP
    THEN
    DARR @ 0< IF
        DNAM DNU @ SYMFIND DUP 0< 0= IF
            CX-TU @ 5 ROT S!
        ELSE DROP THEN
    THEN ;

: CX-GENSTORE ( -- )
    CX-STOR @ 2 = IF
        DPTR @ DFP @ OR IF
            CX-LSLOT @ CX-NUM S" CSLOT! " CX-TYPE
        ELSE SP-TYP @ IF
            S" C8 " CX-TYPE CX-LSLOT @ CX-NUM S" CSLOT! " CX-TYPE
        ELSE
            S" C16 " CX-TYPE CX-LSLOT @ CX-NUM S" CSLOT! " CX-TYPE
        THEN THEN
    ELSE
        DPTR @ DFP @ OR 0= IF
            SP-TYP @ IF S" C8 " ELSE S" C16 " THEN CX-TYPE
        THEN
        DNAM DNU @ CX-ENAME S" ! " CX-TYPE
    THEN ;

: CX-DOINIT ( -- )
    CX-NEXT
    DARR @ 0<> CX-TK @ 3 = AND IF
        CX-INITSTR CX-NEXT
    ELSE
        CX-NEW @ DARR @ 0= AND CX-STOR @ 2 <> AND IF CX-EMITSCALAR THEN
        CX-ASSIGN CX-RVAL
        CX-GENSTORE
    THEN ;

: CX-VARONE ( -- )
    CX-INFN @ IF
        SP-STAT @ IF 4 ELSE 2 THEN
    ELSE
        SP-STAT @ IF 3 ELSE 0 THEN
    THEN CX-STOR !
    DNAM DNU @ SYMFIND 0< CX-NEW !
    CX-STOR @ 2 = IF
        CX-SLOT @ 31 > IF S" too many locals" CX-ERR THEN
        CX-SLOT @
        1 CX-SLOT +!
    ELSE 0 THEN
    CX-ADDVAR
    CX-STOR @ 2 <> CX-INFN @ AND IF CX-HOIST-ON THEN
    CX-TK @ [CHAR] = <> CX-NEW @ AND IF
        DARR @ IF CX-STOR @ 2 = IF CX-EMITLOCALARR ELSE CX-EMITARR THEN
        ELSE CX-STOR @ 2 <> IF CX-EMITSCALAR THEN THEN
    THEN
    CX-TK @ [CHAR] = = IF CX-DOINIT THEN
    CX-STOR @ 2 <> CX-INFN @ AND IF CX-HOIST-OFF THEN ;

: CX-FUNDEF ( -- )
    CX-INFN @ IF S" nested function" CX-ERR THEN
    CX-FUNSYM
    0 CX-BL ! 0 CX-HL ! 0 CX-SL !
    0 CX-LVL ! 0 CX-HP ! 0 CX-DSP ! 0 CX-SCOPEP ! 0 CX-SSP !
    PN-N @ CX-SLOT !
    #SYMS @ CX-SPUSH
    CX-ADDPARAMS
    1 CX-INFN !
    3 CX-SINK !
    CX-EMITPARAMS
    CX-TK @ [CHAR] { <> IF S" expected {" CX-ERR THEN
    CX-NEXT
    BEGIN CX-TK @ [CHAR] } <> WHILE
        CX-TK @ 0= IF S" unclosed function" CX-ERR THEN
        CX-STMT
    REPEAT
    CX-NEXT
    CX-SPOP CX-KEEPSCOPE
    0 CX-INFN !
    0 CX-SINK !
    CX-HOIST CX-HL @ CX-TYPE
    S" :NONAME 64 CFRAME" CX-TYPE CX-CR
    CX-BODY CX-BL @ CX-TYPE
    CX-CR S" CRET@ CUNFRAME" CX-TYPE CX-CR
    S" ; IS " CX-TYPE
    CX-FN CX-FNU @ CX-CF CX-CR ;

: CX-PROTO ( -- )
    CX-FUNSYM ;

: CX-ONEDECL ( -- )
    BEGIN
        CX-DECLARATOR
        DFUN @ IF
            CX-KRTYPES
            CX-TK @ [CHAR] { = IF CX-FUNDEF 1 ELSE
                CX-PROTO
                CX-TK @ [CHAR] , = IF CX-NEXT 0 ELSE
                    [CHAR] ; CX-EXPECT 1
                THEN
            THEN
        ELSE
            CX-VARONE
            CX-TK @ [CHAR] , = IF CX-NEXT 0 ELSE
                [CHAR] ; CX-EXPECT 1
            THEN
        THEN
    UNTIL ;

: CX-LOCALDECL ( -- )
    0 SP-EXT ! 0 SP-STAT ! 0 SP-TYP ! 0 SP-SAW !
    CX-SPECS
    CX-GIF
    CX-ONEDECL
    CX-GTHEN ;

: (CX-STMT) ( -- )
    CX-TK @ [CHAR] ; = IF CX-NEXT ELSE
    CX-TK @ [CHAR] { = IF CX-DOBLOCK ELSE
    S" if" CX-ID IF CX-DOIF ELSE
    S" while" CX-ID IF CX-DOWHILE ELSE
    S" do" CX-ID IF CX-DODO ELSE
    S" for" CX-ID IF CX-DOFOR ELSE
    S" switch" CX-ID IF CX-DOSWITCH ELSE
    S" return" CX-ID IF CX-GIF CX-DORETURN CX-GTHEN [CHAR] ; CX-EXPECT ELSE
    S" break" CX-ID IF CX-GIF CX-DOBREAK CX-GTHEN [CHAR] ; CX-EXPECT ELSE
    S" continue" CX-ID IF CX-GIF CX-DOCONT CX-GTHEN [CHAR] ; CX-EXPECT ELSE
    CX-ISSPEC? IF CX-LOCALDECL ELSE
    CX-GIF CX-EXPR CX-RVAL S" DROP " CX-TYPE [CHAR] ; CX-EXPECT CX-GTHEN
    THEN THEN THEN THEN THEN THEN THEN THEN THEN THEN THEN ;

: CX-TOPDECL ( -- )
    0 SP-EXT ! 0 SP-STAT ! 0 SP-TYP ! 0 SP-SAW !
    CX-SPECS
    CX-ONEDECL ;

\ ---------- driver ----------

: CX-RESET ( -- )
    CX-RELEASE
    0 #SYMS ! 0 NPP ! 0 CX-PP ! 0 ILVL !
    0 CX-ML ! 0 CX-BL ! 0 CX-HL ! 0 CX-SL !
    0 CX-SINK ! 0 CX-NOEMIT ! 0 CX-INFN ! 0 CX-REP !
    0 CX-LVL ! 0 CX-DSP ! 0 CX-SCOPEP ! 0 CX-HP ! 0 CX-SSP !
    0 CX-PD ! 0 CX-STR# ! 0 PN-N ! 0 CX-DBG !
    S" NULL" 0 CX-DEFCONST
    S" INT_MAX" 32767 CX-DEFCONST
    S" INT_MIN" -32768 CX-DEFCONST
    S" RAND_MAX" 32767 CX-DEFCONST
    S" EOF" -1 CX-DEFCONST ;

: CX-HEADER ( -- )
    S" ANEW CC64_USER_MODULE" CX-TYPE CX-CR
    S" ONLY FORTH ALSO DEFINITIONS DECIMAL" CX-TYPE CX-CR
    S" FROMLIB S" CX-TYPE  34 CX-CH  BL CX-CH
    S" CC64/CC64-RT.FTH" CX-TYPE
    34 CX-CH
    S"  INCLUDED" CX-TYPE CX-CR ;

\ Break the finished text at IF ELSE THEN BEGIN WHILE REPEAT UNTIL
\ and indent the enclosed words. Existing line breaks stay.
: CX-FCH ( c -- )
    CX-BL @ CX-FAN @ >= IF ." CC64: output full" CR -1 THROW THEN
    CX-FA @ CX-BL @ + C!  1 CX-BL +! ;
: CX-FNL ( -- )
    CX-FBOL @ IF EXIT THEN
    CX-BL @ 0> IF
        CX-FA @ CX-BL @ + 1- C@ 32 = IF
            -1 CX-BL +!  -1 CX-FCOL +!
        THEN
    THEN
    10 CX-FCH  0 CX-FCOL !  1 CX-FBOL ! ;
: CX-FIND+ ( n -- )  CX-FIND @ + 0 MAX CX-FIND ! ;
: CX-FINDENT ( -- )
    CX-FBOL @ 0= IF EXIT THEN
    CX-FIND @ 0 MAX 20 MIN 2 *
    BEGIN DUP WHILE BL CX-FCH 1 CX-FCOL +! 1- REPEAT DROP
    0 CX-FBOL ! ;
: CX-FOUT ( a u -- )
    DUP CX-FCOL @ + 72 > CX-FCOL @ 0> AND IF CX-FNL THEN
    CX-FINDENT
    BEGIN DUP WHILE OVER C@ CX-FCH 1- SWAP 1+ SWAP 1 CX-FCOL +! REPEAT
    2DROP  BL CX-FCH  1 CX-FCOL +! ;
: CX-SAME? ( a u -- f )  CX-RAW CX-RAWU @ 2SWAP CXS= ;
: CX-FMTWORD ( -- )
    S" IF" CX-SAME? IF
        CX-RAW CX-RAWU @ CX-FOUT CX-FNL 1 CX-FIND+
    ELSE S" ELSE" CX-SAME? IF
        CX-FNL -1 CX-FIND+ CX-RAW CX-RAWU @ CX-FOUT CX-FNL 1 CX-FIND+
    ELSE S" THEN" CX-SAME? IF
        CX-FNL -1 CX-FIND+ CX-RAW CX-RAWU @ CX-FOUT CX-FNL
    ELSE S" BEGIN" CX-SAME? IF
        CX-RAW CX-RAWU @ CX-FOUT CX-FNL 1 CX-FIND+
    ELSE S" WHILE" CX-SAME? IF
        CX-RAW CX-RAWU @ CX-FOUT CX-FNL 1 CX-FIND+
    ELSE S" UNTIL" CX-SAME? IF
        CX-FNL -1 CX-FIND+ CX-RAW CX-RAWU @ CX-FOUT CX-FNL
    ELSE S" REPEAT" CX-SAME? IF
        CX-FNL -2 CX-FIND+ CX-RAW CX-RAWU @ CX-FOUT CX-FNL
    ELSE CX-RAW CX-RAWU @ CX-FOUT
    THEN THEN THEN THEN THEN THEN THEN ;
: CX-FMT ( -- )
    CX-ML @ 4 * 1024 MAX DUP CX-FAN ! ALLOCATE THROW CX-FA !
    0 CX-BL !  0 CX-FIND !  1 CX-FBOL !  0 CX-FCOL !  0 H-A !
    BEGIN H-A @ CX-ML @ < WHILE
        CX-MAIN H-A @ + C@
        DUP 32 = OVER 9 = OR IF DROP 1 H-A +!
        ELSE DUP 10 = OVER 13 = OR IF DROP 1 H-A +! CX-FNL
        ELSE DROP 0 CX-RAWU !
            BEGIN
                H-A @ CX-ML @ < 0= IF 1 ELSE
                    CX-MAIN H-A @ + C@
                    DUP 32 = OVER 9 = OR OVER 10 = OR OVER 13 = OR IF
                        DROP 1
                    ELSE
                        CX-RAWU @ 150 < IF
                            CX-RAW CX-RAWU @ + C!  1 CX-RAWU +!
                        ELSE DROP THEN
                        1 H-A +!  0
                    THEN
                THEN
            UNTIL
            CX-RAWU @ IF CX-FMTWORD THEN
        THEN THEN
    REPEAT
    CX-FNL
    CX-BL @ CX-MAINN > IF
        CX-FA @ FREE DROP ." CC64: output full" CR -1 THROW
    THEN
    CX-FA @ CX-MAIN CX-BL @ MOVE
    CX-BL @ CX-ML !
    CX-FA @ FREE DROP ;

: CX-RUN ( -- )
    CX-RESET
    CX-INB CX-INU @ CX-TRY
    0= IF S" can't open input" CX-ERR THEN
    DUP 0> IF OVER CX-KEEP THEN
    CX-LEN ! CX-SRC !
    0 CX-CP !  1 CX-LN !  1 CX-BOL !
    CX-INB CX-INU @ 0 CX-SETPATH
    0 CX-ML !  0 CX-SINK !
    CX-HEADER
    CX-NEXT
    BEGIN CX-TK @ WHILE CX-TOPDECL REPEAT
    CX-FMT
    CX-OUTB CX-OUTU @ W/O CREATE-FILE THROW CX-FID !
    CX-MAIN CX-ML @ CX-FID @ WRITE-FILE THROW
    CX-FID @ CLOSE-FILE THROW
    CX-RELEASE ;

: CX-SETIN ( a u -- )
    DUP CX-INU !  CX-INB SWAP MOVE ;
: CX-SETOUT ( a u -- )
    DUP CX-OUTU !  CX-OUTB SWAP MOVE ;

: CC64 ( ina inu outa outu -- )
    CX-OUTU !
    CX-JA !
    CX-INU !
    CX-DA !
    CX-DA @ CX-INB CX-INU @ MOVE
    CX-JA @ CX-OUTB CX-OUTU @ MOVE
    CX-RUN ;

: CX-MAKOUT ( -- )
    CX-INB CX-OUTB CX-INU @ MOVE
    CX-INU @ CX-OUTU !
    -1 H-A !  -1 H-U !
    0 CX-I !
    BEGIN CX-I @ CX-INU @ < WHILE
        CX-INB CX-I @ + C@
        DUP [CHAR] / = IF DROP CX-I @ H-U ! ELSE
        DUP [CHAR] . = IF DROP CX-I @ H-A ! ELSE
        DROP THEN THEN
        1 CX-I +!
    REPEAT
    H-A @ H-U @ > IF
        S" .fth" CX-OUTB H-A @ + SWAP MOVE
        H-A @ 4 + CX-OUTU !
    ELSE
        S" .fth" CX-OUTB CX-OUTU @ + SWAP MOVE
        4 CX-OUTU +!
    THEN ;

\ A Library/ name, or any name while FROMLIB is armed, is the installed
\ library. An absolute path is kept. The .fth is then the sibling of that
\ absolute path, so CREATE-FILE does not fall through to the source tree.
: CX-TAKELIB ( a u -- )
    CX-LIBCAT DUP 0= IF DROP EXIT THEN
    2DUP CX-EXISTS IF CX-SETIN FROMLIB-OFF ELSE 2DROP THEN ;

: CX-ABSIN ( -- )
    CX-INU @ 0= IF EXIT THEN
    CX-INB C@ [CHAR] / = IF EXIT THEN
    CX-INB C@ [CHAR] ~ = IF EXIT THEN
    CX-INB CX-INU @ S" Library/" CX-HEAD? IF
        CX-INB 8 + CX-INU @ 8 - CX-TAKELIB EXIT
    THEN
    FROMLIB? IF CX-INB CX-INU @ CX-TAKELIB THEN ;

: CC64-TO-FILE ( a u -- )
    CX-SETIN CX-ABSIN CX-MAKOUT CX-RUN ;

: CC64-FILE ( "path" -- )
    BL WORD COUNT CC64-TO-FILE ;

: CX-FCREATE ( a u -- )
    W/O CREATE-FILE THROW CX-FID ! ;
: CX-FWRITE ( a u -- )
    CX-FID @ WRITE-FILE THROW ;
: CX-FCLOSE ( -- )
    CX-FID @ CLOSE-FILE THROW ;
: CX-SLURP1 ( a u -- addr len )
    CX-TRY DUP 0= IF S" can't open" CX-ERR THEN DROP ;

: CC64-E2E ( a u -- )
    DUP CX-E2EU !  CX-E2EB SWAP MOVE
    S" /tmp/cc64-e2e.c" CX-FCREATE
    S" /Users/thomaszimmer/Documents/XCodeProjects/EditForth/Forth/Resources/Library/CC64/c/include/test-setup.h"
    CX-SLURP1 CX-FWRITE
    CX-E2EB CX-E2EU @ CX-SLURP1 CX-FWRITE
    CX-FCLOSE
    S" /tmp/cc64-e2e.c" CX-SETIN
    S" /tmp/cc64-e2e.fth" CX-SETOUT
    CX-RUN
    S" /tmp/cc64-e2e.fth" INCLUDED ;

: (CX-ASFUNC) ( -- )
    VT-NAM VT-NAMU @ CX-IMPLICIT DROP
    1 VT-FUN ! ;

' (CX-UNARY) IS CX-UNARY
' (CX-ASSIGN) IS CX-ASSIGN
' (CX-EXPR) IS CX-EXPR
' (CX-STMT) IS CX-STMT
' (CX-ASFUNC) IS CX-ASFUNC
' (CX-DECLARATOR) IS CX-DECLARATOR
