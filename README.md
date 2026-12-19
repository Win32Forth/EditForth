# EditForth

**Public domain.**

**EditForth** is a macOS Forth editor + Forth runtime workspace. It is a
**separate project** from [64Forth](https://github.com/Win32Forth/64Forth)
and [64Edit](https://github.com/Win32Forth/64Edit), so those apps can keep
evolving on their own (including 64Forth remaining a console-first Forth).

**Version:** **2.9.3** (build **55**). Disk image
`Releases/EditForth-2.9.3-macOS.dmg` (one app). The 2.9.2 image stays:
`Releases/EditForth-2.9.2-macOS.dmg`. The 2.9.1 image stays:
`Releases/EditForth-2.9.1-macOS.dmg`. The 2.9.0 image stays:
`Releases/EditForth-2.9.0-macOS.dmg`. The 2.8.13 image stays:
`Releases/EditForth-2.8.13-macOS.dmg`. The 2.8.12 image stays:
`Releases/EditForth-2.8.12-macOS.dmg`. Releases keeps disk images from
the past week. GitHub keeps four releases: v2.9.3, v2.9.2, v2.9.1, and
v2.9.0.

**2.9.3:** `APPSAVE name` writes `name.app` with the current dictionary
and no editor. The dictionary is not stripped. The saved app runs
`MAIN`. If `MAIN` returns, the Forth console is there. If `MAIN`
throws, the console prints `APPSAVE MAIN: exception` and stays. `BYE`
quits. `CORES` must be off. The name is one word. `.app` is added when
the name has no extension. APPSAVE will not replace the running app.
Allocated memory, open files, and graphics windows are not saved. The
saved app is ad-hoc signed. It is not notarized. EditForth itself still
opens the editor. GitHub keeps v2.9.3, v2.9.2, v2.9.1, and v2.9.0. The
2.8.13 and 2.8.12 disk images stay in Releases while they are inside
the week.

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

**2.6.0:** a left file list under `~/Documents/EditForth` (Docs open,
`Docs/GettingStarted.txt` in the editor), editor tabs only over the editor,
a status bar (Edit Forth, the open file path, Ask Forth show/hide), window
title **EditForth**, Restart, and boot-time module lines on Show Boot
Messages. System sources (Assembler, AutoLoad, Debugger, Emitter, Hyper,
Reference, Sources, Testing) live in `System` beside `Library`. RUN/F5 types
a highlighted word, otherwise the last definition in the file just included;
Return runs that line.

**2.5.6:** the circled help marks in Ask Forth open a dialog.

**2.5.5:** each Ask Forth model profile has a context window (Ollama
`num_ctx`, default **32K**).

**2.5.4:** Ask Forth keeps one `AskForth-N.fth` session (earlier drafts are
`\` line comments); **Edit → Toggle Line Comment** (⌘/) adds or removes a
leading `\ `.

**2.5.3:** the Forth menu **Open EditForth Folder** opens
`~/Documents/EditForth`. **EditForth.app** is one app. It runs a second
process of the same executable as the Forth companion. First public release
was **v2.0.0**.

Product umbrella: **EditForth**. Internal source trees keep **64Edit** /
**64Forth** filenames and symbols so changes can be backported with fewer
rename conflicts.

## Ask Forth (local AI) 

**About Ask Forth** **About Ask Forth** The term Ask Forth was coined by
Grok AI, when I asked about adding AI support to EditForth. I am a paying
subscriber of Grok, and I therefore own any code or new Term Grok produces
for me. The term Ask Forth and AskForth sounded like new and unused terms to
me, and terms that another company might want to snatch up to use for their
product, so I did some research, and found no company on the internet that
had been using the terms Ask Forth or AskForth. Therefore, since the
software I write on my own, like EditForth is always placed in the public
domain, I also publicly commit the term Ask Forth, and AskForth to copyright
2026 Thomas Zimmer, and they are hereby released for free use by anyone, as
long as the use of the term is for the advancement of the Forth computer
language, whether that use is private or commercial.

I don't particularly like having to do this, but as far as I know there is
no other way to protect such a term and prevent it from being locked away by
some other company.

If you don't agree with me, and can provide sufficient evidence that Ask
Forth or AskForth are already being used by your company, I will happily
release my copyright.

**View → Ask Forth** (⌥⌘A) opens a trailing panel. Default provider is local
**[Ollama](https://ollama.com)**; you can also choose **llama.cpp (local)**
(`llama-server`) or **OpenAI-compatible** (SpaceXAI / xAI, LM Studio, etc.).
For Ollama, install it and pull a model
before Ask or Agent Enhance Reply will return answers:

```bash
ollama pull gemma4:e4b
```

Leave Ollama running. The panel default is **`gemma4:e4b`**. Other tags that
work: **`gemma4:12b`** (better answers, much more memory) and
**`gemma4:31b-cloud`** (fast cloud path — not fully local). llama.cpp is a
separate provider: install `llama-server`, download a GGUF, and start the
server yourself. The commands, including a 24 GB Mac example, are in
[`Forth/Resources/Docs/Ask-Forth.md`](Forth/Resources/Docs/Ask-Forth.md)
under **llama.cpp (local)**.

Typical use: open **Ask Forth**, ask a question, and watch
`~/Documents/EditForth/AskForth/AskForth-N.fth` fill as the reply streams.
Later Asks continue that file until **New session**. Earlier drafts stay as
`\` line comments; INCLUDE loads only the newest section. **Agent Enhance
Reply** replaces that live section after a headless test. Edit as needed,
then **INCLUDE**. **Library context** defaults to `Library/Sample` and also
searches **`System/Reference`** (Forth 2012); **Library…** can use
**Hybrid** retrieve with Ollama **`nomic-embed-text`** (pull once, then
**Rebuild Index…**) so paraphrased questions still find ANS stack effects.
Optional **Fetch URLs in Prompt** and **View → Open Web Page** (⇧⌘L) bring
web pages into Ask. Full how-to:
[`Forth/Resources/Docs/Ask-Forth.md`](Forth/Resources/Docs/Ask-Forth.md).

## Not eForth

**EditForth is not a derivative of eForth.** The names are only a little
alike. If it *were* a derivative of eForth, it would probably be a pretty
nice Forth.

## Layout

One Xcode project. The **EditForth** scheme builds one app. The engine
sources stay in `Forth/` and are linked into that app. The **64Forth**
scheme still builds a standalone `64Forth.app` when you want Forth without
the editor.

| Folder | Product | Role |
|--------|---------|------|
| `Editor/` | **EditForth.app** | Editor UI (from 64Edit; sources still SixtyFourEdit*) |
| `Forth/` | Linked into **EditForth.app** | Forth runtime (`forth.s` kernel, host, Library). Socket path stays `~/Library/Application Support/64Forth/edit.sock` |

```text
EditForth/
  EditForth.xcodeproj   # schemes: EditForth, 64Forth
  Editor/
  Forth/                # App, Host, Kernel, Resources, …
  Releases/             # EditForth-*-macOS.dmg + install aids
  README.md
  DESIGN.md
  ROADMAP.md            # release automation + EditForth editor/emit plans
```

Two **separate processes** of one executable; one project window in Xcode.

## Direction

- Editor workspace with a status strip and **Start Forth**.
- The Forth REPL lives **inside** the editor when docked (embedded console).
- The same **EditForth** executable runs again as a headless **companion**
  (`--companion`): kernel + `edit.sock`, no console window of its own.
- Companion **GRAPHICS** / App Output works from the docked console (open,
  blit, KEY); bare `FLOAD` / `EDIT` use EditForth panels.
- Status strip **INCLUDE** (F4), **RUN** (F5), **EMIT**; emit directives and
  Sample notes: **[ROADMAP.md](ROADMAP.md)**,
  `Forth/Resources/Docs/EMIT-AUTO.md`.
- **Undock** moves the REPL to a floating window; the red close button
  **hides** it (**Unhide Forth** brings it back); **Dock** embeds it under
  the strip again.
- **64Forth** and **64Edit** stay separate projects. EditForth 2.5.0 ships as
  one app.

## Status

**Run the system by double clicking the EditForth.app icon.** EditForth
starts, then launches itself again as the embedded companion. If that
companion does not connect, the **Start Forth** button launches the same
executable with `--companion`. Connection is still
`~/Library/Application Support/64Forth/edit.sock`. User files and the
default Forth working directory are **`~/Documents/EditForth`** (Library /
System / Docs under that tree). AutoLoad is `System/AutoLoad`. The file list
starts with Docs open, and `Docs/GettingStarted.txt` opens in the editor.
FLOAD/CHDIR start there; dig into subfolders as needed (no FROMLIB for
normal loads).

### Embedded companion console

**Start Forth** runs this app again as an embedded companion (no Forth
console window). While connected, Start Forth button is hidden. The editor
hosts `DockedConsoleView` when docked; typing and output go over
`edit.sock`. **Undock** opens a floating titled window; closing that window
with the red traffic light hides the console (companion keeps running) and
the strip shows **Unhide Forth**. **Dock** returns the console under the
strip. Quit EditForth terminates the launched companion process. **Help →
Show Boot Messages** appends retained cold-bootstrap `Loading:` /
`Finished Loading:` text to the console (not shown automatically at
startup).

## Build

In Xcode, the scheme menu (next to the Run button) lists **EditForth** and
**64Forth**.
Choose **EditForth** and Build/Run. That produces one **EditForth.app**. The
Forth engine is inside it.
Choose **64Forth** only when you want the standalone Forth app, without the
editor.

```text
DEVELOPER_DIR=/Applications/Xcode-beta.app/Contents/Developer

# One app: editor + companion engine
xcodebuild -project EditForth.xcodeproj -scheme EditForth \
  -configuration Debug -derivedDataPath DerivedData/EditForth-debug build
```

## Install (DMG)

1. Open the disk image (or the matching GitHub release asset).
2. Drag **EditForth.app** onto the Applications link in that window.
   An image from 2.8.5 or earlier has no link. Drag the app into Applications.
3. The first time you open EditForth, macOS asks you to confirm that you
   downloaded it from the internet. Click Open.

This copy is signed with a Developer ID and notarized by Apple. It does not
stop running after a week.

A Mac set to allow apps from the App Store only will still refuse it.

The editor starts a second process of the same app. They talk over
~/Library/Application Support/64Forth/edit.sock automatically. Older two-app
disk images, through 2.3.9, still need both apps approved the first time.
    
## License

Public domain. Do what you want.
