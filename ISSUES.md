# EditForth — issues and solutions

**Baseline:** **2.9.2** / build **54** (disk image
`Releases/EditForth-2.9.2-macOS.dmg`; the 2.9.1 image stays; the 2.9.0 image
stays; the 2.8.13 image stays; the 2.8.12 image stays). Releases keeps disk
images from the past week. GitHub keeps four releases: v2.9.2, v2.9.1,
v2.9.0, and v2.8.13.

**2.9.2:** Releases keeps EditForth disk images from the past week and
removes older ones. GitHub keeps four EditForth releases. This release
keeps the 2.9.1, 2.9.0, 2.8.13, and 2.8.12 images in Releases. GitHub
keeps v2.9.2, v2.9.1, v2.9.0, and v2.8.13. The 2.8.12 disk image stays
in Releases while it is still inside the week.

**2.9.1:** Install downloads the new app into Downloads as
`EditForth-<version>-macOS.dmg`. The update dialog says so. The disk
image stays there after EditForth installs, so you can open it later
and go back to that version. A download that does not match GitHub is
not left in Downloads. An older disk image already in Downloads is left
alone.

**2.9.0:** The EditForth menu has **Automatically Check for Updates**
under **Check for Updates…**. It is checked by default. Unchecking it is
remembered, and EditForth does not ask GitHub when it opens. **Check for
Updates…** still checks.

**2.8.13:** Ask Forth Provider includes **llama.cpp (local)**. It talks
to `llama-server` on the OpenAI chat route. EditForth does not start the
server. The starter profile **llama.cpp local** uses
`http://127.0.0.1:8080/v1`, an empty model (the loaded GGUF), temperature
0.70, and thinking off. The context menu does not change `-c`. An API
key is sent only when the server was started with `--api-key`. Library
search stays on Ollama `nomic-embed-text`. Setup, including a 24 GB Mac
`llama-server` command, is in `Docs/Ask-Forth.md`. Do not pass `-ngl 99`
on a 24 GB Mac.

**2.8.12:** Local `.html` files open as Web tabs. Command-click and
`target=_blank` open a new Web tab. Download to EditForth saves under
`Documents/EditForth/Downloads`. GitHub `/blob/` and theForthNet
`current-view` URLs fetch the raw file. INCLUDE, FLOAD, and EMIT accept
`.4th`. `SYNONYM` discards the old name after `ALIAS`. Kernel `[:` and
`;]` quotations. Command-/ uncomment treats a Forth `\` comment as `\`
alone or `\` then space or tab. `Library/Sample/macro.fth` is Wil Baden's
MACRO wordset. `Docs/Samples.html` lists Forth sources to port.

**2.8.11:** Review keeps notes and drops a replacement program after
them. Status is `Replacement program dropped. The notes were kept.` A
Forth-only reply stays. Copy on a Stack model line is only the
`( before -- after )`. Reversed `DO` and a self-call by name are named
on those copy lines. An 80-character run that repeats, including inside
one paragraph, is cut after the first copy. Ollama omits `think` when
the model has no thinking capability, and retries once without `think`
on HTTP 400. Hybrid retrieve skips AskForth session files. Headless
Ask Forth is `EditForth --askforth`. `Library/Lisp` is Mark Probst's
Lisp in Forth, MIT license. `FROMLIB FLOAD Lisp/lisp.fth`. Locals are
`{: name :}`. `UNLOOP EXIT` in a word with locals is valid.

**2.8.10:** Ask Forth writes one job per word, named as a verb, with the
stack comment right after the name. A Stack model comment marked copy is
copied. A line marked not inferred stays not inferred. Locals are
`{: name :}`. Every `IF` and `ELSE` ends with `THEN`. `DO` is
`( limit start -- )`: `5 0 DO` counts 0 through 4, and `0 n DO` runs
once. A word calls itself with `RECURSE`. `UNLOOP` only drops the loop
parameters. Loadable Forth goes in one fenced block, then the reply
stops. Agent Enhance keeps the live section when the run ends
`DONE (ok)` with an empty data stack, and when the same kernel error
comes back. A follow-up that clips the session sends a checkpoint of
the objective, the cut text, and the last error. If the same paragraph
is repeated back to back, Ask Forth keeps the first copy.

**2.8.9:** `Library/CC64` is Philip Zembrod's cc64 Small-C, retargeted so it
runs in EditForth and emits colon definitions. The C sources, tests, and
headers are the original cc64 files. `CC64.FTH` is the EditForth translator.
It keeps signed 16-bit ints and host pointer addresses. Generated Forth
breaks a line at `IF`, `ELSE`, `THEN`, `BEGIN`, `WHILE`, `REPEAT`, and
`UNTIL`, and indents the enclosed words. `FROMLIB FLOAD CC64/CC64.FTH`, then
`FROMLIB S" CC64/c/samples/hello-host.c" CC64-TO-FILE`. Right-click a folder
in the file list and choose Open Folder to open that folder in Finder. The
word after `CHAR` or `[CHAR]` is a character, so `[CHAR] (` does not paint
the rest of the file as a comment.

**2.8.8:** Each Ollama profile has Think before answering. New profiles
start on, matching `qwen3.5`. A saved profile that turned thinking off stays
off. A profile with no saved value thinks. The context menu adds 256K
(262144 tokens). 32K stays the default. 256K matches `qwen3.5:4b`. On this
24 GB Mac, keep `qwen3.8:27b` at 8K or 16K. OpenAI-compatible profiles do
not send the think field or `num_ctx`.

**2.8.7:** Julia pictures. Key 6 (tiger) keeps the stack. R (random) keeps
one style number. ? (help) restores the pixels and frees the buffer it
allocated. `JULIAV444.fth`, `JULIAV444-CORE4.fth`, `JULIAV444-CORE8.fth`,
and `JULIAV444-CORE20.fth` all have that fix. An emitted program that uses
`LEAVE`, including anti-julia (key 2), compares threaded cells with the
image `(LOOP)` and `(+LOOP)`. Emitting `JULIAV444-CORE20` marks up to 2048
words. A fixed-point constant such as `1 46 LSHIFT` or `JV-100` stays a
number. The pack command keeps its full path. An emitted `CORES` program
schedules its workers in the stand-alone app, and each worker has its own
`PAD`. A click that zooms is reported once, then the button reads up.
`MANSHOW-CORE` stays up when you click to zoom.

**2.8.6:** The disk image includes a link named Applications that points at
/Applications, beside EditForth.app and README.txt. Drag the app onto that
link. The 2.8.5 image does not include the link.

**2.8.5:** Check for Updates, and the check when EditForth opens, look at
the latest GitHub release. A newer release offers Install and Later. Install
downloads the one `EditForth-<version>-macOS.dmg`, checks the size and the
GitHub sha256, and requires one notarized EditForth signed by Thomas Zimmer.
A Developer ID copy is replaced in place. A copy from Xcode or from the disk
image stays where it is, and the new app is put in Applications. Unsaved
files are reviewed before EditForth quits. Cancel does not install. The
published 2.8.4 image does not include this check.

**2.8.4:** Ask Forth has a Chat | Stack Picture switch under the title. Chat
is the prompt and the agent. Stack Picture follows the caret in the open
`.fth`, `.fs`, or `.f` file, or an untitled buffer, including the split pane
that last moved the caret. The left side is the data stack after the word
just before the caret. Names read bottom to top, and the top of stack is the
rightmost name. The right side lists catalog words whose inputs match that
stack. A word that consumes more of the stack is listed first. A caret in
the middle of a word keeps only the names that start with the letters
already typed. The list does not insert text. An unknown word, `EXECUTE`,
`CATCH`, or a path that does not continue offers no words.

**2.8.3:** The Skill menu stays on the same line as the Skill label when the
Ask Forth panel is narrow. The circled i sits to the right of that menu,
with a space between them. Include Library context, Fetch URLs in Prompt,
Include web search, and Tool agent each end with a circled i that opens that
option's note. In Library…, a circled i to the right of Hybrid explains
Keyword, Semantic, and Hybrid, with those names in bold.

**2.8.2:** Ask Forth keeps the last three prompts in full and one line for
each older prompt. A long prompt or a long live section keeps its end. The
status line says `· context clipped` when that history, the instruction
file, or the caret excerpt was cut. Ask sends the lines around the reference
file's caret and does not write that file. With Tool agent on,
`search_reference` looks up other lines and `ask_user` asks one question,
with up to three choices. The answer is the next `\ Prompt N:` block. The
Skill menu is (none), Explain, Word, Review, or Port. The circled i beside
it explains each one, with the name in bold. A prompt that starts with
`/explain`, `/word`, `/review`, or `/port` uses that skill for the one Ask.
Skill text is `Library/AskForth/<skill>.txt`. Every Ask includes
`Documents/EditForth/AskForth/INSTRUCTIONS.txt`. The first Ask creates that
file when it is missing. Recent reopens an older `AskForth-N.fth`. Previous
draft makes the last commented-out section the live Forth again and leaves
the header as it is.

**2.8.1:** `Docs/Forth-Early-Years.md` is a chronology of Chuck Moore's
1958–1971 account, from his 1991 essay "Forth - The Early Years." The same
file is in `System/Reference` so Ask Forth can find it. The old spellings in
it are not the words to type now.

**2.8.0:** The editor colors Forth source. Glossary words are blue. `:`,
`;`, `:NONAME`, and `EXIT` are red bold. Conditionals, including `FOR` and
`NEXT`, are orange bold. Numbers are purple. Quoted strings, including `,"`,
are green. Comments are gray italic. Hover shows the wordset, stack effect,
and summary. A name defined in the open file says it is defined in this
file. Kernel `,"` compiles a counted string at HERE and aligns. `FOR` /
`NEXT` count from n down through 0, so the body runs n+1 times. GRAPHICS
`SPACES`, `U.R`, and `.R` write on the grid. Bytes 176 through 223 draw as
CP437 shades, box drawing, and blocks. CLOCK seconds and year bars are 177,
minute and day bars are 178, and hour and month bars are 219. The frame is
185 through 206. CLOCK loads with `ONLY FORTH ALSO DEFINITIONS GRAPHICS`,
`: CLOCK` calls `WINDOW-OFF`, and `PREVIOUS` returns to the console. Esc
leaves the clock with `EXIT`. Pascal keyword text uses `KW,"`.
`Library/FixPoint/FIXEDPOINT32.fth` is the 32-bit-cell fixed-point file and
aborts unless `1 CELLS` is 4. `Library/SOWM` is a floating-window policy
with an EditForth screen, a ball, and lines. This disk image is signed with
a Developer ID and notarized by Apple.

**2.7.6:** L in `Library/Juliav444` loads a Win32Forth parameter file on all
four programs. `JV-INI ( c-addr u -- ior )` returns 0 when the keys that
were present were stored, and 1 when the file could not be opened. Style 1
selects Mandelbrot. Any other `julia-style` selects Julia. A missing key
keeps its value. Xx and Yy are ignored. Sound is still not included.

**2.7.5:** `CORES` runs later activations on up to ten worker queues,
`64Forth.core.0` through `64Forth.core.9`. No core is pinned. The first ten
tasks each take an idle processor. A later task waits. The processor that
finishes runs the oldest waiting task, so a fast core can finish more than
one task while a slow core is still on its first. `PAUSE` keeps that
processor. `EXECUTE`, `DEPTH`, `SP0`, and `CLEARSTACK` use the running
task's stack. A worker `DEFER` paints in the column it was given. The
graphics grid cap is 384 by 192 cells, 3072 by 3072 pixels. Option held on a
mouse button sets bit 1024. `Library/Juliav444` is Jos v.d. Ven's Julia and
Mandelbrot walker (public domain; the z^2+c formula is Marcel Hendrix,
iForth, 1994). `FROMLIB FLOAD Juliav444/JULIAV444.fth` then `JULIAV444`.
`JULIAV444-CORE4`, `JULIAV444-CORE8`, and `JULIAV444-CORE20` draw the same
picture on four cores, eight cores, and twenty column bands. CORE20 uses all
ten processors. Load one Julia file per session. Pixels stay at 28 fraction
bits. Do not set `XBITS` in these files. Left click centers and zooms in by
2. Option-click zooms out by 2. Space holds a finished slide. S opens a
picture save panel and offers PNG, JPEG, or TIFF. `(APP-FILE-SAVE-PICTURE)`
is that panel. `(APP-FILE-SAVE-AS)` is unchanged for the text editors. Ini
files and sound are not in this copy. `MANSHOW-CORE` still uses four worker
cores.

**2.7.4:** Ask Forth traces each colon definition from an empty data stack
before the model answers. An underflow is an input, and the first missing
item is top of stack. A comment marked copy is the one to repeat. A line
marked not inferred is not a guess. Unknown words are not `( -- )`. The
Prompt, the earlier session, and the open `.fth` / `.fs` / `.f` Reference
are checked separately. A traced comment wins over a Library excerpt for
that definition. The session header records `Stack model: on`. With Tool
agent on, the model can call `stack_effect`. A `.md` or `.markdown` tab
opens in a read-only formatted preview, the way Xcode shows Markdown.
Preview | Source switches to the text editor. Relative links open beside the
file. http and https open outside the app. The live reply wraps near 80
columns. A `\` comment continues as a comment. A `."` string stays on one
line. The button beside Prompt reads Output folder. `ANS_COMPLIANCE.md` and
`THROW_CODES.md` replace the RTF files, and the Markdown docs are wrapped
near 80 columns.

**2.7.3:** `Library/FixPoint/FIXEDPOINT.fth` adds `X/`, `XSQRT`, `XSIN`, and
`XCOS`. `XUNIT` is immediate and compiles 2^XBITS when the file loads. `X*`
shifts the double product and rounds toward zero. `+`, `-`, `2*`, and `2/`
are the cell words. `XSIN` and `XCOS` stay within 2 cells inside a few
turns. `XLN`, `XEXP`, `XLOG`, `XALOG`, `XATAN`, `XASIN`, `XACOS`, and
`XATAN2` stay within 3 cells. `XLOG` is base 10. `XATAN2` takes y then x.
`XBITS` is a `CONSTANT`. The file defines 28 only when `XBITS` is not
already defined. `MANSHOW-COOP` and `MANSHOW-CORE` define 52 before the
load. The log, exp, and inverse-trig constants are written for 28 fraction
bits.

**2.7.1:** recent-folder menu (ten roots; Choose Folder…; the Forth folder
stays `~/Documents/EditForth`). `Library/WinEd/WINED64.fth` translates
Win32Forth `wined.F`. Eight slots, EditForth keys, Command-Q leaves the
editor, quit asks once per dirty file, open allocates twice the file size
and at least 4096 bytes, and edits grow that buffer. A file is never
truncated. `WINDOW` `SIZE:` and `?RESIZE:` are a separate Mac window. ANS
file words run in an `EMIT-WINDOW-APP` image (`FILE-SIZE` is
`( fileid -- ud ior )`). Stand-alone blit skips the claim and release calls,
so the window is not a field of `?`. `LEAVE` and `(DO)` are not branch
offsets. A `DOES>` `CELL+` object is imported at CFA+24. `RESIZE` is host
slot 33. `EMIT-WINDOW-APP WINED64` builds the editor.

**2.7.0:** cooperative tasks (`TASK:` `ACTIVATE` `SLEEP` `WAKE` `STOP`
`MULTI` `SINGLE`), cold start `SINGLE`, per-task `WORD` / `PAD` / `HLD` /
`SOURCE`, console-only `INCLUDE`, block load, and `GROWMEMORYMB`. Samples in
`System/Testing/Tasking/` are `1TASKCLOCK.fth`, `2TASKSCRATCH.fth`,
`3TASKSEM.fth`, `4TASKQUEUE.fth`, `5TASKCORES.fth`, and `6TASKSLICE.fth`.
`CLAIM` `RELEASE` `WAIT` `SIGNAL`: `1` is free, `0` is taken.
`GRAPHICS-SEM`, `CONSOLE-SEM`, and `DICT-SEM` start free. `MAILBOX`,
`>MBOX`, `MBOX>`, `QUEUE`, `>Q`, `Q>`, and `Q-DEPTH` move cells without
moving `HERE`. `4TASKQUEUE.fth` moved 4096 cells, high-water depth 15 of 16.
`CORES` runs later activations on up to four worker queues. `COOP` returns
to the cooperative scheduler. `5TASKCORES.fth` overlapped 100000 cells,
`overlap=1`, `cbad=0`. `SLICE` `( n task -- )` is console-only. It allots n
bytes, rounded up to a cell, from the console `HERE` onto one sleeping task.
The user area is 280 bytes and the task block is 11736 bytes. A sliced
cooperative task can `CREATE` and `ALLOT` without moving the console `HERE`.
An unsliced background `ALLOT` is refused. While `CORES` is on,
shared-dictionary allot and header linking take `DICT-SEM`, and a
private-slice allot does not. `6TASKSLICE.fth` printed `answer=42`,
`buf=99`, and `bare-hit=0`. `Library/FixPoint/FIXEDPOINT.fth` is
introductory and incomplete (`XBITS` default 28, `XUNIT`, `F>X`, `X>F`,
`X*`; no division, square root, or trig). `MANSHOW`, `MANSHOW-COOP`, and
`MANSHOW-CORE` start at 40 iterations and print the refresh time in
milliseconds. The tasking apps plot with `X*` and stop a refresh when input
arrives. A graphics window stays selectable during a long draw. See
`MULTI-TASKING.md`.

**2.6.4:** kernel float stack, `TO` reports an undefined name, `FPICK`,
`PUSH-ORDERS` / `POP-ORDERS`, `Library/Sample/IMAGE-OUT.fth`, `GCLOCK.fth`,
line-number breakpoints.

**2.6.3:** a second command while Forth is still evaluating shows on the
status line and clears when that command returns. HYPER restamps System/ and
skips colon words in assembly sources. SPLAT, LINEWALK, MANGEN, and MANSHOW
input fixes. Library/Forth1968CM is the 1968 IBM 1130 Forth.

**2.6.2:** Library/TCOM is removed. The ports are in Library/Sample. The tab
strip scrolls when names overflow. A selected tab is pale green, or pale
yellow when the file is read-only. View → Open GitHub in Safari opens the
EditForth repository. One `EditForth.app`: the editor and a companion
process of the same executable (`--companion`). Previous ship **2.5.4** /
build **24**. Before that **2.5.2** / build **22**, **2.5.1** / build
**21**, **2.5.0** / build **19**, and **2.3.9** / build **18** (two apps on
the DMG).

**2.6.1:** status bar reads EditForth, then the version, then the open file
path. Docs and System open read-only. Loads accept only .fth, .fs, and .f,
and refuse system files except System/Testing. PAUSE flushes console output
and waits 1 ms. Find and Replace is ⌘⇧F. Search in Folders is ⌥⌘F. The find
bar shows both rows.

**2.6.0:** file list (Docs open, GettingStarted.txt), editor-only tabs,
status bar, fixed window title, System folder (AutoLoad included), RUN from
the included file's last definition, Restart, boot module lines on Show Boot
Messages.

**2.5.6:** Ask Forth circled help opens a dialog.

**2.5.5:** Ask Forth context window (Ollama `num_ctx`, default 32K).

**2.5.4:** Ask Forth keeps one session file (earlier drafts are `\` line
comments); **Edit → Toggle Line Comment** (⌘/). Background HYPER-REINDEX,
status-strip result, Search in Folders rows, and **Modify Search** in
**2.3.9**. Ask Forth undock + compact help + quit visibility fix in
**2.3.8**; Mac ANS **FALIGNED** (3.5) + EditForth **Help → Show Boot
Messages** (3.4) in **2.3.7**; AskForth header + setup banner + nomic
Prepare… in **2.3.6**; model profiles + Temperature + 8192 tokens + Stop +
Library hybrid/semantic RAG in **2.3.5**; web search / Tool agent /
OpenAI-compatible in **2.3.3**; Ask Forth first ship in **2.3.0**.
Post-ship: ⌘-click VIEW no longer opens Xcode (3.6).
**Updated:** 2026-12-10.

**Scope:** EditForth is one app as of 2.5.0 (editor process + companion
process). The 64Forth scheme still builds a standalone app. Standalone
64Forth **1.5.4** / 64Edit repos are historical; no backport (see 3.3).

## Status key

| Mark | Meaning |
|------|---------|
| **Fixed** | In the working tree. Solution is what shipped in source, not a proposal. |
| **Open** | Not done. |
| **Limit** | Behaves this way on purpose. |
| **Won't do** | Deliberately not pursued. |

---

## Fixed

### 1.1 Space / F6 stepped into colon calls after Break Now — **Fixed**

**Problem:** After Break Now, Space, F6, and Step Over single-stepped into a
colon call (`MAINX`, `SHOW-TIME`) instead of running the call and stopping
after it.

**Why:** Break ASAP sets `debug_floor = 0` so the first pause can land in
the current frame. `next_debug` used `cbz floor, 2f`, which jumped past the
step-over and step-out checks. `DBG-STEP-OVER` still stored `debug_over`,
but nothing read it.

**Solution:** In `Forth/Kernel/forth.s`, a zero floor branches to the
over/out checks (`cbz floor, 20f`), not to the pause peek. Over and out
still run when floor is 0. Kernel rebuild required.
`Resources/System/Sources/forth.s` is kept in sync with
`Forth/Kernel/forth.s`.

### 1.2 Literal and branch highlight — **Fixed**

**Problem:** The green wash sat on the wrong token, especially on `LIT` /
`SLIT` / branch payload cells (`off=0 len=0`), then fell through to “find
this name near the line.”

**Why:** dbg-map has one slot per body cell. The payload slot is empty.
Pause IP often lands there. `DBG-MAP-CELL#` is `DBG-BODY#` then `1-` (kernel
counts from CFA+8; the map indexes from `>BODY`, CFA+16). That index math
was already correct; the empty slot was the miss.

**Solution:** `DBG-MAP-SPAN-RESOLVE` in `System/Debugger/dbg-map.fth` uses
the current slot when `len <> 0`. If the slot is empty and the previous kind
is LIT, SLIT, or BR, it uses the previous slot’s span. `DBG-PUBLISH-SPAN`
and `DBG-MAP-HL` call it. Smoke: `Testing/DbgSpan/span-check.fth`
(`DBG-SPAN: PASS`).

**DO-CLOCK follow-up (fixed):** Step Over in `DO-CLOCK` jumped because
branch alignment tried `IF` before `WHILE` and `ELSE` before `REPEAT`. The
first hit was a later `IF`/`ELSE`, so `WHILE`, `REPEAT`, and the words
between them never got spans. Name fallback then highlighted the wrong
occurrence. `DBG-ALIGN-BRANCH` keeps the **closest** forward alias
(`IF`/`WHILE`/`UNTIL`, or `ELSE`/`REPEAT`/`AGAIN`). After the fix, every
`DO-CLOCK` call slot has a span in source order (`WHILE` at the inner
`0BRANCH`, `REPEAT` at the following `BRANCH`, `UNTIL` at the outer
`0BRANCH`). Restart the companion so Autoload reloads `dbg-map.fth`.

### 1.2b Highlight against an unsaved buffer — **Fixed**

**Problem:** Spans are file UTF-8 offsets. A dirty editor tab does not match
the file the map was built from, so the wash landed on the wrong characters.

**Solution:** In `ContentView`, if the matching tab `isDirty`, the location
is applied with `off=0 len=0` so the editor uses the name near the VIEW
line. One console note per dirty spell:
`debug highlight: buffer has unsaved edits — using the word name, not the file span`.
A clean buffer uses the span again.

### 1.3 Break Now while KEY is blocked — **Fixed** (CODE still a limit)

**Problem:** Pause during a blocking `KEY` or graphics `(APP-KEY)` wait did
nothing until the wait returned and Forth hit `NEXT`.

**Why:** `debug_break_asap` is only noticed by `NEXT`. A host wait does not
run `NEXT`.

**Solution:**

- `kernel_debug_break_pending` reports the flag.
- Console `KEY` (`handleKeyFromKernel`): if Break Now is pending, return `-2`
  and do not take a character. `XKEY` treats `-2` as “back IP up onto `KEY`
  and re-enter `next_debug`,” so the pause shows `KEY` and a later step runs
  `KEY` again. The caller does not see a fake key.
- Graphics `(APP-KEY)` / `waitKey`: if Break Now is pending, return `-1`
  immediately so the `BEGIN (APP-KEY) … WHILE` loop returns to `NEXT` and
  can pause.

**Limit:** A tight `CODE` word that never calls `KEY` or `NEXT` still runs
until it returns to threaded code. No watchdog aborts machine code.

### 1.4 Run to Here on a definition header — **Fixed** (wording)

**Problem:** Right-clicking `: initiate-seed` said “token not in debugger
map.” The call inside `MAINX` is the real target.

**Why:** Run to arms one threaded cell (`debug_runto_ip`). A header is not a
cell in a colon body.

**Solution:** Map miss `-3` in `debug-runto.fth` now prints:
`runto: not a call site (click the use inside a definition, not the : header)`.
Still console-only, no modal. Run to does not turn into `BREAK` on the
word’s xt.

### 1.5 Gutter breakpoint marks — **Fixed**

**Problem:** Breaks were only a pale-red / gray wash and a popover list.

**Solution:** While the breakpoint wash scans the buffer, it records each
matching line. `LineNumberRulerView.setGutterMarks` draws a dot in the
gutter: red if any match on that line is enabled, gray if every match is
disabled. The in-text wash is unchanged. The dot follows the name, not a
dbg-map span, so it can mark more than one use of the same word. Clicking
the gutter does not toggle; F9 / ⌘\ still does.

### 1.6 F9 / ⌘\ while DEBUG is paused — **Fixed**

**Problem:** Toggle Breakpoint worked only when idle. While paused, evaluate
is rejected, so `TOGGLE-BREAK` could not run.

**Solution:** `kernel_break_toggle_name` FINDs the name in the current
search order and toggles the 8-slot table. No `EVALUATE`.
`ForthEditorServer` handles `.toggleBreakpoint` on the I/O queue before the
busy/evaluate path. Returns: added (`1`), removed (`2`), `undefined: name`
(`0`), `BREAK table full` (`-1`). The editor no longer refuses the key while
armed. Idle and paused use the same path.

### 1.7 Idle Arm — **Fixed**

**Problem:** **Arm** worked only while already paused. From idle you had to
type `BPGO name`.

**Solution:** `armBreakGo(runWord:)` while idle sends `BPGO` for the caret
token if it is one Forth word, otherwise the first **enabled** breakpoint.
The Breakpoints **Arm** button is enabled while connected, not only while
paused. An empty table and no caret word still tells you to set a breakpoint
or type `BPGO <word>`.

### 1.8 Break Now did not end when you returned — **Fixed**

**Problem:** `DEBUG name` disarms when the return stack gets shallower than
`DBG-ON`. After Break Now, `debug_floor` stayed 0, so the session stayed
armed until Continue or Stop.

**Why:** Floor 0 was required so the first pause could happen in the current
frame. Setting floor to the current RSP would have skipped that stop
(`same frame → do not pause`).

**Solution:** On the Break Now hit (label `24` in `next_debug`), after
clearing `debug_break_asap`, store `debug_floor = RSP + 8` (one cell
shallower, the caller). The current word stays deeper, so single-step still
pauses. Returning past that word disarms, same idea as `DBG-ON`. The 1.1 fix
remains so over/out still run if floor is ever 0.

### 1.9 Debugger library drift — **Fixed**

**Problem:** Autoload reads `~/Documents/EditForth/Library`. The ship copy
is `Forth/Resources/Library`. They are not the same files. Update User Data
only copies missing files, so a newer Debugger library in the app never
replaced a stale Documents copy.

**Solution:** `FileHost.syncNewerShippedFiles` copies shipped `Library`,
`System` (including AutoLoad), and `Docs` files into Documents when the
shipped file is missing or newer. A Documents file that is newer than the
app is left alone. Called at the end of `installUserTree` (launch and
**Update User Data**). **Restore Shipped Files** still replaces the whole
tree.

### 2.1 Compare with Disk did not watch the file — **Fixed**

**Problem:** **File → Compare with Disk** built the hunk list once. A later
write on disk stayed stale until **Reload Diff**.

**Solution:** `BufferDiskDiffSession` opens the file with `O_EVTONLY` and a
`DispatchSource` for write, extend, rename, and delete. Those events call
`reload()`. **Reload Diff** and **Revert to Disk…** stay. Still no keyboard
shortcut (⌘⇧D is CHDIR).

### 2.2 RUN ignored the caret — **Fixed**

**Problem:** F5 / RUN always filled the console from `LAST`.

**Solution:** `prepareRunLine(_:name:)` types a highlighted word when the
selection is one Forth word (`forthHighlightedWord`). A bare caret is
ignored, so the `\` on the first line of a file is not the run word. With
nothing selected, it types the last `: NAME` in the file just passed to
INCLUDE or FLOAD (`ForthColonScan`). If that file has no colon definition,
it queries `LAST`. Return still runs the line. ⌘F5 is `DEBUG`, ⌘⇧F5 is
`BPGO`. The editor, the global F5 monitor, the Forth menu, and the RUN
button all use that rule. Restart clears the remembered name.

### 2.3 EMIT had no function key — **Fixed**

**Problem:** INCLUDE is F4 and RUN is F5. EMIT was only a button and a menu.

**Solution:** Idle **F6** calls EMIT Current (`EditorTextView` when the
editor is focused, `DebugKeyMonitor` otherwise). While a debug session is
armed, F6 stays Step Over.

### 2.4 Debug chrome was too tall — **Fixed**

**Problem:** While debugging, INCLUDE / RUN / EMIT and the Debug toolbar
were both under the splitter.

**Solution:** While `isDebugSessionArmed`, those three buttons are hidden.
The strip shows `· debugging` and `F6 over · F7 into · view mode: Space/i`.
Pause stays on the strip. The Debug toolbar stays below the splitter. The
buttons return when the session ends.

### 2.5 Letter keys only in view mode — **Fixed** (hint)

**Problem:** Space / i / o / g / q step only in view mode. In edit mode they
type. That looked like Space was broken.

**Solution:** The armed status strip says to use F6/F7, and Space/i only in
view mode. Edit mode still does not steal Space. F6–F8 work in either mode.

### 4.2 Headless debugger check — **Fixed** (library half)

**Problem:** `release.sh validate` ran ANS-VALIDATE and Hayes only. A
dbg-map or `DEBUGGER-END` regression could pass `prep`.

**Solution:** `validate` also runs
`FROMLIB FLOAD Testing/DbgSpan/span-check.fth`. The log must contain
`DBG-SPAN: PASS` and `DEBUGGER-END: PASS` and must not contain
`DBG-SPAN: FAIL`. Checked here: both PASS, depth 0. Space-over, Break Now,
and paused F9 still need a live pause; they are not driven by this script.

### 4.3 Shipped in 2.2.0

The 2.2.0 DMG includes this working tree: kernel rebuild,
`DBG-MAP-SPAN-RESOLVE`, nearest branch alignment, `debug-runto.fth`,
`kernel_break_toggle_name`, `kernel_debug_busy`, and
`Testing/DbgSpan/span-check.fth`. STATUS states that 2.1.0 Break Now + Space
stepped into colon calls.

---

## Still open

### 1.10 Two copies of the kernel sources — **Not worth a change**

`Forth/Kernel/` is what you edit. The **Copy System** build phase copies
`forth.s`, `kernel_api.h`, the boot `.inc` files, and the kernel `.fth`
files into `Forth/Resources/System/Sources/` and then into the app. A debug
or release build of the companion does that. `release.sh` does not copy them
itself. `System/Sources/README.txt` lives only in Sources.

### 3.1 GRAPHICS window is not the console — **Limit**

Dock and undock move the Forth console only. GCLOCK and other App Output
windows stay separate. Esc in the graphics window quits that app. q / Stop
in the debugger aborts the session. The windows are not merged.

### 3.2 BYE quits EditForth — **Fixed**

`BYE` in the console quits the editor the same way as Cmd-Q. Dirty tabs get
Save / Don’t Save / Cancel. Cancel leaves the editor and Forth running. A
confirmed quit stops only the companion process this editor launched.
Standalone 64Forth (no editor client) still quits on `BYE`.

### 3.7 INCLUDE on a clean Untitled — **Fixed**

A clean Untitled tab has nothing to save. INCLUDE and F4 open the load
panel, open the picked file, close that Untitled tab, then
`ANEW <stem>_MODULE` and INCLUDE. A dirty Untitled still saves first. Forth
→ FLOAD… still includes without opening the editor and without `ANEW`.

### 3.8 Emitted app landed in Documents/EditForth — **Fixed**

`EMIT-APP` and `EMIT-WINDOW-APP` used the companion working directory
(`~/Documents/EditForth`). They now write `<source-dir>/<STEM>/` beside the
last included file (app, image, and log). The status EMIT button already did
that and names the app after the file. `*-TO` still takes an explicit
directory. With no included file, the default is still the companion folder.

### 3.9 Terminal emit aborted in PATCH-BL-ABS — **Fixed**

`EMIT-APP` and `EMIT-NO-WINDOW` died on a plain `B` inside `KEY`
(`b next_debug`) with `stand-alone cannot veneer abs B`. Stand-alone now
tail-branches a copyable target and NOPs a host-only one (the debugger
edge). `(PUTCHAR)`, `(WRITE-STDOUT)`, and `(GETCHAR)` are copied with a null
hook so they use `write(1)` / `read(0)`. Window emit was already fine.

### 3.10 Failed emit log ignored the source path — **Fixed**

`parseEmitAutoFilePath` kept the space after `S"`, so ` /path` failed the
absolute-path test and the log fell back to
`Documents/EditForth/emit-failed.emit.log`. The space is trimmed. A failed
`EMIT-AUTO-FILE` logs in `<source-dir>/<STEM>/`.

### 3.11 BYE after a load memory fault left the editor — **Fixed**

A load that prints `memory access error` returns to the console. `BYE` after
that can exit the companion without `requestQuit`. The editor remembers a
console `BYE`, and a companion process that exits on its own (not a crash,
and not a stop the editor asked for) quits EditForth the same way as Cmd-Q.

### 3.4 Show Boot Messages missing from EditForth Help — **Fixed**

**Problem:** Cold-bootstrap `Loading:` / `Finished Loading:` chatter is
retained in the companion and shown via **Help → Show Boot Messages**, but
that item lived only on the **64Forth** menu bar (standalone GUI or
companion when frontmost). While EditForth owns the console, users never saw
it.

**Solution:** EditForth **Help → Show Boot Messages** sends
`EditorRequest.showBootMessages` over `edit.sock`; the companion appends
`=== Cold bootstrap messages ===` plus `bootTranscript` to the EditForth
console (same text as companion Help). Disabled when Forth is disconnected.
Both `IPCProtocol.swift` copies stay in sync.

### 3.6 ⌘-click VIEW also opened Xcode — **Fixed**

**Problem:** Console ⌘-click / VIEW correctly opened the source in EditForth
(pending-goto + browse mode) and also opened the same file in Xcode (or the
system default editor).

**Cause:** `FileHost.openInSystemEditor` only skipped
`NSWorkspace.shared.open` when `64Edit.app` was found *and* a sock client
was connected. EditForth is the sock client but is not `64Edit.app`, so VIEW
fell through to the system opener.

**Solution:** If `ForthEditorServer.hasConnectedClients`, write pending-goto
/ notify and return — do not launch 64Edit or call `NSWorkspace.open`.

### 3.5 Mac FALIGNED returned a flag — **Fixed**

**Problem:** `FloatHost` opcodes 73–75 (`FALIGNED` / `SFALIGNED` /
`DFALIGNED`) returned an “already aligned?” flag (`-1`/`0`). `kernel2.fth`
DOC strings and `FALIGN` (`HERE DUP FALIGNED SWAP - ALLOT`) expect ANS
address round-up, so Mac `FALIGN` could `ALLOT` a huge value and abort.
`host.fth` had been written to match the flag behavior.

**Solution:** Mac host now returns the first aligned address ≥ `addr`
(8-byte for `FALIGNED`/`DFALIGNED`, 4-byte for `SFALIGNED`), matching ANS
and the Windows host. `host.fth` checks `0→0`, `1→8`, `8→8`, and
`1 SFALIGNED → 4`.

### 3.3 Standalone 64Forth is still 1.5.4 — **Won't do**

Standalone Win32Forth/64Forth (**1.5.4**) and 64Edit do not get these
debugger/editor fixes. A cherry-pick of `forth.s`, `kernel_api.h`, and
`System/Debugger` into the old tree is wasted dual maintenance.

**Decision:** Keep EditForth (and its in-tree companion) as the living line.
Archive the standalone **64Forth** / **64Edit** GitHub repos when ready and
leave **v1.5.4** as history. If a future “64Forth + some other editor” is
needed, start from EditForth and extract the companion rather than revive
the old 64Forth project.

### 4.1 Release script stops before git — **Limit**

`scripts/release.sh prep` bumps, archives, validates (ANS, Hayes, dbg-span),
emit-smokes VED64, and builds the DMG. It does not delete the old DMG,
commit, push, or run `gh release create`. That stays a human step. Leave
`HYPER.NDX` unstaged.

### CODE without NEXT — **Limit**

Break Now cannot stop inside a `CODE` word that never returns to ITC `NEXT`.
See 1.3.

---

## Out of scope

### Replacing `edit.sock` with NSXPC

EditForth and companion 64Forth talk over the Unix domain socket  
`~/Library/Application Support/64Forth/edit.sock` (JSON `EditorRequest` /
`ForthResponse`). That path already carries console I/O, panels, debugger,
and BYE. **NSXPC** would change the transport to Apple’s typed XPC APIs
(`ForthEngineXPC` is only a sketch in `IPCProtocol.swift`). Payloads would
still be `Data`/JSON. Large rewrite, little user-visible gain — not planned.

### Listing / xref UI and TCOM / SIMARM64 highlighting

No EditForth panels for Forth **listings** (SEE-style decompile) or **xref**
browsers. Kernel console words (`SEE`, `REF` / `XREF` / …) stay as they are.
No TCOM-dialect syntax mode and no SIMARM64/`TDBG` debug wash in the editor;
ITC debug highlight is what EditForth has. Those IDE extras were deferred on
purpose.

### Retiring old SZ-EDITOR stubs beyond what dbg-map already bypasses

**SZ-EDITOR** (in-app facility grid editor) is gone; editing is EditForth /
was 64Edit. Leftover stubs remain: `DBG-ED-*` DEFERs that once bound to
`SZ-*`, Hyper `HYPER-*-XT` slots that stay 0, facility/host comments and
key-injection paths, stale docs.

**Already bypassed:** `dbg-map.fth` / `DBG-MAP-BIND` slurps source, resolves
spans, and publishes them over `edit.sock` — no SZ-EDITOR required for debug
highlight or Run to Here.

**Out of scope:** a cleanup pass to delete or rename all remaining SZ
wiring. High churn / break risk for little user-visible gain. Leave the
stubs.

### Interactive sample runs inside `release.sh`

`prep` already does **non-interactive** checks: ANS-VALIDATE, Hayes,
dbg-span, and VED64 **emit-smoke** (`EMIT-AUTO-FILE` → `VED64.app` + clean
log). That proves Emitter packaging, not that GCLOCK/DOODLE/TETRA windows
behave under a real GUI.

**Out of scope:** driving interactive Sample apps (launch, keys/clicks,
window assertions) from `release.sh`. Needs a logged-in desktop, automation,
and flaky timing — poor fit for a batch release script. Spot-check samples
by hand when needed. ROADMAP keeps full interactive Sample runs deferred.

### Making Run to Here stop on a definition header

**Run to Here** arms one threaded cell (`debug_runto_ip`) — a **call site**
inside a colon body. A `: name` header is not a threaded cell, so it cannot
be a runto target.

**Already done (1.4):** clicking a header prints  
`runto: not a call site (click the use inside a definition, not the : header)`
instead of a vague map miss. Run to does **not** become `BREAK` on the
word’s xt.

**Out of scope:** redefining header clicks as “stop when this word runs”
(entry/BREAK/first-cell). That is a different feature; use Break / gutter /
BPGO for word-level stops.
