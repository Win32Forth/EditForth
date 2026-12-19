# EditForth design notes

## Version

Marketing **2.9.3** / build **55**. Disk image **2.9.3**
(`Releases/EditForth-2.9.3-macOS.dmg`, one app). The 2.9.2 image stays
(`Releases/EditForth-2.9.2-macOS.dmg`). The 2.9.1 image stays
(`Releases/EditForth-2.9.1-macOS.dmg`). The 2.9.0 image stays
(`Releases/EditForth-2.9.0-macOS.dmg`). The 2.8.13 image stays
(`Releases/EditForth-2.8.13-macOS.dmg`). The 2.8.12 image stays
(`Releases/EditForth-2.8.12-macOS.dmg`). Releases keeps disk images from
the past week. GitHub keeps four releases: v2.9.3, v2.9.2, v2.9.1, and
v2.9.0. **EditForth.app** is one app: the editor process and a
companion process of the same executable. The **64Forth** target remains for
a standalone Forth app. First public release was **v2.0.0**.

**2.9.3:** `APPSAVE name` writes `name.app` with the current dictionary
and no editor. The dictionary is not stripped. The saved app runs
`MAIN`. If `MAIN` returns, the Forth console is there. If `MAIN`
throws, the console prints `APPSAVE MAIN: exception` and stays. `BYE`
quits. `CORES` must be off. The name is one word. `.app` is added when
the name has no extension. APPSAVE will not replace the running app.
Allocated memory, open files, and graphics windows are not saved. The
saved app is ad-hoc signed. It is not notarized. EditForth itself still
opens the editor, and AutoLoad is unchanged. GitHub keeps v2.9.3,
v2.9.2, v2.9.1, and v2.9.0. The 2.8.13 and 2.8.12 disk images stay in
Releases while they are inside the week.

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

**2.7.1:** the folder name above the file list is a menu of the ten most
recent folders. Choose Folder… picks another. That menu does not change
`~/Documents/EditForth`. `Library/WinEd/WINED64.fth` is a text editor
translated from Win32Forth `wined.F`. `FROMLIB FLOAD WinEd/WINED64.fth` then
`WINED64`. The window is the resizable GRAPHICS grid, with eight file slots.
Keys match EditForth. Command-Q leaves the editor. Quit asks once for each
dirty file. Open allocates twice the file size, and at least 4096 bytes, and
later edits grow that buffer. A file is never truncated. `WINDOW` `SIZE:`
and `?RESIZE:` report content size and a resize on a separate Mac window.
ANS file words run in an `EMIT-WINDOW-APP` image. `FILE-SIZE` is
`( fileid -- ud ior )`. A stand-alone graphics blit no longer fills the
window with `?`. `LEAVE` and `(DO)` are not treated as branch offsets. A
`DOES>` `CELL+` object is imported with its class. `RESIZE` is host slot
**33**. `EMIT-WINDOW-APP WINED64` builds that editor. Load the emitter
first.

**2.7.0:** cooperative tasks. Cold start is `SINGLE`. `TASK:` `ACTIVATE`
`SLEEP` `WAKE` `STOP` `MULTI` `SINGLE`. `PAUSE` yields when `MULTI` is on,
then still flushes the console and waits 1 ms. Each task has its own `WORD`
buffer, `PAD`, `HLD`, and `SOURCE`. `INCLUDE`, block load, and
`GROWMEMORYMB` stay on the console task. Samples live in
`System/Testing/Tasking/`: `1TASKCLOCK.fth`, `2TASKSCRATCH.fth`,
`3TASKSEM.fth`, `4TASKQUEUE.fth`, `5TASKCORES.fth`, and `6TASKSLICE.fth`.
`CLAIM` `RELEASE` `WAIT` `SIGNAL` use one cell: `1` is free, `0` is taken.
`GRAPHICS-SEM`, `CONSOLE-SEM`, and `DICT-SEM` start free. `MAILBOX` allots a
value and a full/empty pair. `>MBOX` stores, then signals full. `MBOX>`
waits, reads, then signals empty. `QUEUE` allots a fixed ring. `>Q`
publishes the tail with a release store. `Q>` acquire-loads the tail, then
publishes the head. `4TASKQUEUE.fth` moved 4096 cells with no loss and a
high-water depth of 15 on a 16-slot ring. `CORES` runs later activations on
up to four worker queues. The console stays on its own queue. `COOP` waits,
then uses the cooperative scheduler. `CORES-JOIN` waits until the workers
stop. `5TASKCORES.fth` overlapped two counting loops through the ring:
100000 cells, `overlap=1`, `cbad=0`. `SLICE` `( n task -- )` is
console-only. It allots n bytes, rounded up to a cell, from the console
`HERE` onto one sleeping task. The user area is 280 bytes and the task block
is 11736 bytes. A sliced cooperative task can `CREATE` and `ALLOT` without
moving the console `HERE`. An unsliced background `ALLOT` is refused. While
`CORES` is on, shared-dictionary allot and header linking take `DICT-SEM`,
and a private-slice allot does not. `6TASKSLICE.fth` printed `answer=42`,
`buf=99`, and `bare-hit=0`. `Library/FixPoint/FIXEDPOINT.fth` is
introductory and incomplete. Vocabulary `FIXED-POINT` has `XBITS` (default
28), `XUNIT`, `F>X`, `X>F`, and `X*`. `+` and `-` are the cell words. `X*`
multiplies, then divides the double-cell product by 2^XBITS, rounding toward
zero. Division, square root, and trig are not included. `MANSHOW`,
`MANSHOW-COOP`, and `MANSHOW-CORE` each start at 40 iterations and print the
refresh time in milliseconds. `MANSHOW` draws with floating point.
`MANSHOW-COOP` uses four cooperative tasks. `MANSHOW-CORE` uses four worker
cores. The tasking apps keep the view in floating point and plot with `X*`.
A click, pan, or scroll during a refresh stops that pass. The next action
draws again. While a graphics window is open, mouse and key events are
delivered, so the window stays selectable. `MULTI-TASKING.md` is the design.
A Restart copies newer shipped files before `HYPER-REINDEX`.

**2.6.4:** float arithmetic runs in the kernel. The docked console keeps a
wrapped caret on screen. `TO` reports an undefined name. `FPICK`,
`PUSH-ORDERS`, and `POP-ORDERS` are in the system.
`Library/Sample/IMAGE-OUT.fth` writes a PNG and a JPEG. The graphic clock
file is `GCLOCK.fth`. Click a line number to toggle a breakpoint.

**2.6.3:** a second command while Forth is still evaluating shows
`busy — finish current command first` on the status line and clears when
that command returns. It does not print on the console. HYPER restamps
`System/` as well as `Library/`, and does not take a colon word from a `.s`
or `.inc` file. `SPLAT` no longer asks for a password. `LINEWALK` stays
inside the window. `MANGEN` and `MANSHOW` fill the graphics window; left
click zooms, middle pans, right redraws. `Library/Forth1968CM` is the 1968
IBM 1130 Forth.

**2.6.2:** `Library/TCOM` is removed. Programs from that folder that run
here are in `Library/Sample`. `ZTREE` needs the shell. The tab strip scrolls
when the names do not fit. A selected tab is pale green, or pale yellow when
the file is read-only. View → Open GitHub in Safari opens this repository.

**2.6.1:** the status bar reads **EditForth**, then the version, then the
open file path. Docs and System open read-only. INCLUDE, FLOAD, and EMIT
accept only `.fth`, `.fs`, and `.f`, and refuse system files except
`System/Testing`. `PAUSE` flushes console output and waits 1 ms. Find and
Replace is ⌘⇧F. Search in Folders is ⌥⌘F. The find bar shows both rows in
the console and the editor.

**2.6.0:** left file list under `~/Documents/EditForth` with Docs open and
`Docs/GettingStarted.txt` in the editor; tabs sit over the editor; the top
status bar shows **Edit Forth**, the open file path, and the Ask Forth
show/hide control; the window title stays **EditForth**. Assembler,
AutoLoad, Debugger, Emitter, Hyper, Reference, Sources, and Testing live
under `System`. RUN/F5 fills from a highlighted word, otherwise the last
definition in the file just included. Restart relaunches Forth and clears
the console to `Restarting Forth…`. AutoLoad `:Loading module` lines and the
boot `HYPER-REINDEX` note go to Show Boot Messages.

**2.5.6:** the circled Ask Forth help marks open a dialog.

**2.5.5:** Ask Forth profiles set an Ollama context window (`num_ctx`,
default **32K**).

**2.5.4:** Ask Forth reuses one `AskForth-N.fth` until **New session**
(earlier drafts are `\` line comments; INCLUDE loads the live section);
**Edit → Toggle Line Comment** (⌘/).

**2.5.3:** Forth menu **Open EditForth Folder** opens
`~/Documents/EditForth`.

**2.5.2:** `VIEW` opens `'`, `."`, `S"`, `C"`, `S\"`, and `\`;
`DISKVALUES.fth` is not in Sample.

**2.5.1:** `BYE` quits EditForth like Cmd-Q (dirty sheets; Cancel keeps
Forth); `EMIT-APP` / `EMIT-WINDOW-APP` write `<source-dir>/<STEM>/` beside
the included file; INCLUDE on a clean Untitled opens the picked file, then
includes it.

**2.5.0:** one app, companion via `--companion`.

**2.3.9:** background HYPER-REINDEX (side file, then swap; result on the
status strip); Search in Folders uses three path rows with Choose… and
Clear; search results have **Modify Search**. Since 2.3.7: Ask Forth
**Undock** floating window (visibility survives quit); `info.circle` help
tips; Capture Selected button removed; tighter Prompt spacing. Shipped in
2.3.7: Mac ANS **`FALIGNED` / `SFALIGNED` / `DFALIGNED`** address round-up;
EditForth **Help → Show Boot Messages**. Shipped in 2.3.6:
**AskForth-N.fth** F-PC header (`\\` … `{`); orange **setup banner**;
**nomic** auto-pull / **Prepare…**. Shipped in 2.3.5: **model profiles**,
Temperature 0.3, **8192** tokens, **Stop**, Library hybrid/semantic RAG.
Requires Ollama + a pulled chat model (default `gemma4:e4b`), or an
OpenAI-compatible endpoint; Hybrid/Semantic also need `nomic-embed-text`.
How-to: `Forth/Resources/Docs/Ask-Forth.md`.

## Why a new project

- **64Forth** stays free to remain a console-first Forth app.
- **64Edit** stays the external editor companion for 64Forth over `edit.sock`.
- **EditForth** is the sandbox for a combined editor + dockable Forth UI so
  experiments do not block releases of the existing pair.

Earlier working name **64Forth2** was dropped for that reason.

## Naming

- Umbrella / repo / editor display name: **EditForth**.
- Internal trees keep **64Edit** and **64Forth** filenames, types, and (for
  the Forth app) product/bundle/App Support identity so diffs backport
  cleanly.
- README must keep the **not a derivative of eForth** note.

## Repo layout

```text
EditForth/                 # repo root
  EditForth.xcodeproj      # ONE project; EditForth scheme builds one app
  Editor/                  # editor UI + EditForthMain (companion/agent dispatch)
  Forth/                   # engine sources linked into EditForth.app
  Releases/                # versioned DMG + Gatekeeper aids (2.5.0+ is one app)
  README.md
  DESIGN.md
  ROADMAP.md               # planned release automation + editor/emit UX
```

## Companion GRAPHICS (post-2.0.0)

`(APP-OPEN)` and pixel blits must not `main.sync` from the Forth thread
during sock evaluate — they use a pending-UI queue serviced by
`KernelBridge`’s evaluate pump. Sock `pushKey` feeds App Output only while
that window is open (idle typing must not poison `KEY?`). Bare
`FLOAD`/`INCLUDE` and `EDIT` request EditForth panels over IPC. Editor
status **INCLUDE** / **RUN** / **EMIT** and `EMIT-NO-*` directives: see
`ROADMAP.md` and `Forth/Resources/Docs/EMIT-AUTO.md`. Live Autoload uses
`~/Documents/EditForth`. Copy Sample edits back into
`Forth/Resources/Library/` and Emitter edits into `Forth/Resources/System/`
before shipping. **File → Compare with Disk** (menu only) opens a colored
hunk-list tab for the selected saved buffer vs disk (Reload / Revert); no
FSEvents watch yet.

Two **separate processes** of one executable, one Xcode project. Schemes:
`EditForth` (the app) and `64Forth` (standalone Forth, optional).

Ping launches `Bundle.main.executableURL` with `--companion`. It does not
look for a sibling `64Forth.app`.

### Companion embed (current)

Window overlay docking (separate NSWindow `setFrame` into a slot) failed UX
(float/z-order/overhang). Replaced by:

- **`--companion` / `FORTH64_COMPANION=1`**: `CompanionChannel` — kernel +
  `edit.sock`, `NSApp` activation policy `.regular` (Dock icon and its menu
  bar when that process is frontmost), no editor window.
- **Editor** `DockedConsoleView` under Ping: protected transcript + editable
  tail; `executeCommand` / `pushKey` / streamed `consoleOutput`.
- IPC: `EditorRequest.pushKey`; legacy `dock`/`undock` are no-ops that ack
  `dockState`.
- Lifecycle: editor quit terminates the Ping-launched child `Process` only.
  The companion shares EditForth’s bundle id, so quit must not match running
  apps by bundle id. Full quit-either-ends-both still open.
- GRAPHICS App Output / facility windows remain out of scope while headless.
- **Undock**: EditForth-owned floating `NSWindow` hosting `DockedConsoleView`
  (same companion / sock). Not a second 64Forth GUI process.
- **Dock** / closing the floating window: console returns under Ping.
  Preference `forthDocked` (default true).
- **Menus while EditForth is frontmost:** Forth INCLUDE/FLOAD/CLS and **Help →
  Show Boot Messages** live on EditForth’s menu bar (`ForthMenuSupport` /
  `EditorRequest`). Companion File/Tools/Help (including Show Boot Messages)
  appear only when the companion process’s Dock icon is frontmost.
  Cold-bootstrap `Loading:` / `Finished Loading:` emit stays in
  `KernelBridge.bootTranscript` until requested (`showBootMessages` over
  edit.sock).

## Intended architecture (dock / detach)

1. Default: embedded companion console under Ping (one editor window).
2. **Ping stays in the editor**.
3. Undock = floating console window (editor-owned); **quit editor ends
   companion**.
4. Re-dock always lands **below Ping**.

## Commit exclusions

- Leave `Forth/Resources/Config/HYPER.NDX` unstaged (local Hyper index).
- Leave emit products under `Forth/Resources/Library/PI` and Emitter
  smoke/runner artifacts gitignored.
- Leave xcuserdata unstaged.
