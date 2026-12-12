64Forth Lisp interpreter (Library/Lisp)
=======================================

Lisp in Forth by Mark Probst, originally written for Gforth.
Modified by Tom Zimmer for EditForth.

  https://github.com/schani/forthlisp

Licensed under the MIT License. The author agreed to add this license.

A small dynamically scoped Scheme dialect. The reader, evaluator, and
printer live in lisp.fth. Values are tagged cells: pair, number,
builtin, symbol, special, and compound (lambda). Nil is 0 and prints
as (). The symbol table is a linked list of name, length, value, and
next. Binding for a lambda saves and restores that list.

Load
----
  FROMLIB FLOAD Lisp/lisp.fth

The file prints "Loaded LISP.fth" and then runs the three tests at the
bottom of lisp.fth.

Entry words
-----------
  lisp-load-from-string ( a u -- lisp )
      Read and evaluate Lisp from a string. The last value is left.

  lisp-load-from-file ( a u -- lisp )
      Read at most 8192 bytes from a file with OPEN-FILE and evaluate
      that text. The filename is opened from the current directory.
      A missing file leaves 0.

  lisp-display ( lisp -- )
      Print a Lisp value.

  lisp-eval ( lisp -- lisp )
      Evaluate one already-read value.

Specials
--------
  quote   lambda   define   cond   t

Builtins
--------
  +   -   *   cons   car   cdr   eq?   display

Examples (from lisp.fth)
------------------------
  FROMLIB FLOAD Lisp/lisp.fth

  s" (+ 1 2 3)" lisp-load-from-string lisp-display
  \ displays 6

  s" (define twice (lambda (x) (+ x x))) (display (twice (twice 1))) (define fak (lambda (n) (cond ((eq? n 1) 1) (t (* n (fak (- n 1))))))) (display (fak 5))"
  lisp-load-from-string lisp-display
  \ displays 4 120 ()

  s" test.scm" lisp-load-from-file lisp-display
  \ displays 4 120 ()
  \ OPEN-FILE looks in the current directory. From the Lisp folder the
  \ name test.scm is enough; otherwise pass a full path.

test.scm
--------
  (define twice (lambda (x) (+ x x)))
  (display (twice (twice 1)))
  (define fak
    (lambda (n)
      (cond ((eq? n 1) 1)
            (t (* n (fak (- n 1)))))))
  (display (fak 5))

  twice of twice of 1 is 4. fak of 5 is 120. define leaves (), so the
  last lisp-display after loading the file prints ().

Files
-----
  lisp.fth    Interpreter, specials, builtins, and the three tests.
  test.scm    The twice / fak sample used by lisp-load-from-file.
