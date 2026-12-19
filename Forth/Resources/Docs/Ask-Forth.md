# Ask Forth

**Public domain.** Local AI assistant built into EditForth (**View → Ask
Forth**, ⌥⌘A). First shipped in **EditForth 2.3.0**; editor-file / Agent
Enhance Reply in **2.3.1**; Library Reference, URL fetch, standard boost, and
Web tabs in **2.3.2**; web search, Tool agent, OpenAI-compatible provider, and
Library `.md`/`.swift` / project-folder RAG in **2.3.3**; **model profiles**
(Models…), per-profile Temperature, **8192** completion tokens, **Stop**, and
**Library hybrid/semantic RAG** (`nomic-embed-text`, stack-effects cheat sheet,
auto-rebuild) in **2.3.5**; **AskForth header** (`\\` … `{` with model /
temperature / checked options), orange **setup banner**, and **nomic auto-pull
/ Prepare…** in **2.3.6**; Mac ANS **FALIGNED** and EditForth **Help → Show
Boot Messages** in **2.3.7**; **Undock** floating panel, `info.circle` help
tips, and tighter Prompt layout in **2.3.8**. Background HYPER-REINDEX in
**2.3.9**. **2.5.4:** one session file until **New session**; earlier drafts
are `\` line comments; **Agent Enhance Reply** replaces the live section.
**2.5.5:** per-profile **Context window** (Ollama `num_ctx`, default **32K**).
**2.5.6:** the circled help marks beside Ask Forth, Reference, and 64Forth
Agent open a dialog with that help text. **2.6.0:** the Ask Forth show/hide
button is on the right of the window status bar. **2.6.1:** that bar reads
**EditForth**, then the version, then the open file path. **2.6.2:** Ask Forth
is unchanged. **2.6.3:** Ask Forth is unchanged. **2.7.4:** a stack check
traces each colon definition from an empty data stack
([Stack check](#stack-check)). A `.md` or `.markdown` tab opens as a
read-only formatted preview, the way Xcode shows Markdown, with
**Preview | Source**. The live reply wraps near 80 columns. The button
beside Prompt reads **Output folder**. **2.8.3:** the Skill menu stays
to the right of the word Skill when the panel is narrow. A space sits
between that menu and its circled i. Include Library context, Fetch URLs
in Prompt, Include web search, and Tool agent each end with a circled i.
Library… explains Keyword, Semantic, and Hybrid from the circled i beside
Hybrid. **2.8.4:** Chat and Stack Picture share the panel. Stack Picture
follows the caret in the open `.fth`, `.fs`, or `.f` file, or an untitled
buffer. The left side is the data stack after the word just before the
caret. The right side lists catalog words that fit that stack. The list
does not insert text. **2.8.8:** each Ollama profile has **Think before
answering**. New profiles start on, matching `qwen3.5`. A saved profile
that turned thinking off stays off. The context menu adds **256K**.
**32K** stays the default. **256K** matches `qwen3.5:4b`. On this 24 GB
Mac, keep `qwen3.8:27b` at **8K** or **16K**. **2.8.11:** Review keeps
notes and drops a replacement program after them. Copy on a Stack model
line is only the `( before -- after )`. An 80-character run that
repeats, including inside one paragraph, is cut after the first copy.
Ollama omits `think` when the model has no thinking capability.
Hybrid retrieve skips AskForth session files. Headless Ask Forth is
`EditForth --askforth`. `Library/Lisp` is Mark Probst's Lisp in Forth,
MIT license.

## Requirements (providers)

Ask Forth talks to a pluggable **`LLMClient`** through **saved model
profiles**. Use the panel **Model** picker to switch; open **Models…** to add
or edit name, provider, model id, **Temperature**, **Context window**,
**Think before answering** (Ollama and llama.cpp), Base URL, and per-profile API key.
Temperature defaults to **0.3** (steadier code than typical server defaults
~0.7–0.8) and is sent on every Ask / Enhance request. **Context window** is
Ollama `options.num_ctx`: the token budget for the prompt and the reply
together. The default is **32K** (32768), which matches `qwen2.5-coder:7b`.
Choices are **2K, 4K, 8K, 16K, 32K, 64K, and 256K**. **256K** matches
`qwen3.5:4b`. On this 24 GB Mac, keep `qwen3.8:27b` at **8K** or **16K**.
OpenAI-compatible calls do not send `num_ctx`. llama.cpp does not either:
`llama-server -c` is the window. A saved profile with no
context field loads as **32K**. The model caption shows the size (for
example `32K`). **Think before answering** is Ollama's `think` field when
the model lists a thinking capability, and for llama.cpp the
`chat_template_kwargs` fields `enable_thinking` and `reasoning_effort`.
New profiles start on, matching `qwen3.5`. A saved profile that turned
thinking off stays off. A profile with no saved value thinks. Off skips
the reasoning trace so the context budget stays with the definition and
the kernel transcript. Models such as `qwen2.5-coder:7b` have no thinking
control; Ask Forth omits the field so Ollama does not return HTTP 400.
OpenAI-compatible profiles do not use this switch.
The AskForth header records `Context window: N`, and for an Ollama or
llama.cpp profile `Thinking: on` or `Thinking: off`.

### llama.cpp (local)

Talks to **[llama.cpp](https://github.com/ggml-org/llama.cpp)** `llama-server`
on the OpenAI chat route (`/v1/chat/completions`). EditForth does not install
llama.cpp, does not download a GGUF, and does not start the server. Leave the
Terminal window open while you Ask. **Ctrl-C** in that window stops the server.
Ask Forth **Stop** only cancels the request EditForth already sent.

The starter profile is **llama.cpp local**. After the server is listening,
open **Models…** and check it:

- **Provider:** llama.cpp (local)
- **Model:** leave empty. Ask then uses the GGUF the server already loaded
  (`/v1/models`).
- **Temperature:** **0.70** for a Qwen model with thinking off. The profile
  value is sent on every Ask.
- **Context window:** **8K**. This menu does not change llama.cpp. The real
  window is the `-c` you passed to `llama-server`.
- **Think before answering:** off, matching `--reasoning off` below.
- **Base URL:** **`http://127.0.0.1:8080/v1`**
- **API key:** leave empty unless you started the server with `--api-key`.

Then pick **llama.cpp local** in the Ask Forth profile menu. Library
**Hybrid** and **Semantic** search still use Ollama **`nomic-embed-text`**.
Only the chat goes to llama-server.

#### Install llama.cpp

On a Mac with Homebrew:

```bash
brew install llama.cpp
```

Check that `llama-server` is on your `PATH` (`llama-server --version`). Qwen4
GGUFs need a recent llama.cpp (Homebrew **1.2.0** loaded the text model
below). That build ignores the extra MTP draft tensors packed in the file
(`unused tensor blk.40…`). The model still answers. Speculative decoding is
not used.

#### Download a GGUF

Any GGUF works. Pass its path to `-m`. If the quant is split, pass the
`00001` file and keep the other parts in the same folder.

A 24 GB Mac can run Unsloth **Qwen4-35B-A3B** **UD-IQ4_XS** when the n-gram
table stays on the SSD. Do not `ollama pull` the `qwen4:35b-a3b` tag: that
copy is about 37 GB and asks for more memory than this Mac has. The Unsloth
quant is two files, about 32 GB on disk (20.5 GB weights, 11.5 GB n-gram
table):

```bash
mkdir -p ~/Models/Qwen4-35B-A3B-GGUF/UD-IQ4_XS
cd ~/Models/Qwen4-35B-A3B-GGUF/UD-IQ4_XS
curl -L --fail --retry 8 --retry-all-errors -C - \
  -o Qwen4-35B-A3B-UD-IQ4_XS-00001-of-00002.gguf \
  "https://huggingface.co/unsloth/Qwen4-35B-A3B-GGUF/resolve/main/UD-IQ4_XS/Qwen4-35B-A3B-UD-IQ4_XS-00001-of-00002.gguf"
curl -L --fail --retry 8 --retry-all-errors -C - \
  -o Qwen4-35B-A3B-UD-IQ4_XS-00002-of-00002.gguf \
  "https://huggingface.co/unsloth/Qwen4-35B-A3B-GGUF/resolve/main/UD-IQ4_XS/Qwen4-35B-A3B-UD-IQ4_XS-00002-of-00002.gguf"
```

`-C -` resumes a partial file. The same two files come from
`unsloth/Qwen4-35B-A3B-GGUF`, folder `UD-IQ4_XS`, if you already use the
Hugging Face CLI (`hf download`). The vision projector (`mmproj-*.gguf`) is
a separate download. Ask Forth sends text only, so leave it out.

Quit Ollama, or unload any large model there, before you start llama-server.
On 24 GB the two cannot hold a model this size at the same time.

#### Start llama-server

Do not pass `-ngl 99` on a 24 GB Mac. That pins every layer on the GPU, turns
off llama.cpp’s memory fitter, and Metal reports insufficient memory even
though the process still prints `listening`. A good start has no
`Insufficient Memory` line, then `listening on http://127.0.0.1:8080`.

```bash
llama-server \
  -m ~/Models/Qwen4-35B-A3B-GGUF/UD-IQ4_XS/Qwen4-35B-A3B-UD-IQ4_XS-00001-of-00002.gguf \
  --jinja -c 8192 --port 8080 \
  --load-mode mmap --lazy-mode on \
  -ot "per_layer_token_embd=CPU" \
  --cpu-moe \
  --no-repack \
  --reasoning off \
  --no-reasoning-preserve
```

What those flags do:

- `--port 8080` matches the starter Base URL. With no `--port`, current
  llama-server listens on **9931**. Set Base URL to
  **`http://127.0.0.1:9931/v1`** in that case.
- `-c 8192` is the context window. If the first reply still runs out of
  memory, stop the server and use `-c 4096`.
- `--load-mode mmap --lazy-mode on` and
  `-ot "per_layer_token_embd=CPU"` leave the 11.5 GB n-gram table on the SSD
  until a token needs it. Keep mmap. `--load-mode none` copies those tensors
  into RAM.
- `--cpu-moe` keeps the unused experts out of the Metal heap. CPU and GPU
  share the same 24 GB, so watch Activity Monitor and stop the server if
  swap climbs.
- `--reasoning off` matches **Think before answering** off. Qwen’s
  non-thinking temperature is **0.7**, which the profile sends. Ask Forth
  does not send `top_p`, `top_k`, or `presence_penalty`.

A single-file GGUF uses the same command with your own `-m` path. You can
drop `--cpu-moe` and the `-ot` line when the whole file fits without them.
A server started with `--api-key` needs that same key saved on the profile.

### Ollama (local)

Talks to **[Ollama](https://ollama.com)** on this Mac
(`http://127.0.0.1:11434`). Without Ollama running and a model installed,
**Ask** / **Agent Enhance Reply** cannot answer with a local profile.

1. Install the **Ollama** app (or CLI) from https://ollama.com and leave it
   running.  
2. Pull a **chat** model (EditForth does **not** auto-download multi‑GB chat
   models):

```bash
ollama pull gemma4:e4b
```

3. Pick an Ollama profile in Ask Forth (starter: **Ollama gemma4:e4b**).

When you open Ask Forth, an orange **setup banner** appears if Ollama is down
or the selected chat model is missing (with the exact `ollama pull …` command).

**Default chat model tag:** **`gemma4:e4b`**. Also useful:
**`qwen2.5-coder:7b`**, **`gemma4:12b`**, **`gemma4:31b-cloud`**. Create or
pick a profile in **Models…** for the tag you pulled.

The **chat** model answers questions. Library **Hybrid/Semantic** retrieve uses
a separate **embedding** model (`nomic-embed-text`) — see
[Library embeddings](#library-embeddings-nomic-embed-text) below.

### OpenAI-compatible (SpaceXAI / local mlx / others)

Uses HTTP **`/v1/chat/completions`**. In **Models…**, set **Base URL**
(SpaceXAI default **`https://api.x.ai/v1`**; local mlx often
**`http://127.0.0.1:1234/v1`**).

1. Create an API key when needed (for xAI: [console.x.ai](https://console.x.ai)
   → API Keys).  
2. In **Models…**, paste the key for that profile and click **Save** (Keychain
   **per profile**). Or export **`XAI_API_KEY`** before launch (SpaceXAI
   fallback). Local servers often use a dummy key such as **`local`**.  
3. Set **Model** (e.g. **`grok-4.7`**, or a full on-disk MLX path for
   `mlx_lm.server`).

First launch migrates your previous Provider / Model / Base URL / key into
profiles and adds starters **Ollama gemma4:e4b**, **llama.cpp local**,
**SpaceXAI grok-4.7**, and
**Local mlx :1234** when appropriate.

Streaming and Tool agent use the same OpenAI tools message shape. Cloud use
needs network access and incurs provider charges.

**Most users should prefer Ollama or SpaceXAI.** EditForth does not start a
local MLX, LM Studio, or llama-server process; something else must already
be listening on the profile’s Base URL.

### Advanced: local MLX on port 1234 (`mlx_lm.server`)

Ask Forth’s **Local mlx :1234** profile expects an OpenAI-compatible server at
**`http://127.0.0.1:1234/v1`**. Opening an LM Studio **chat** alone is not
enough — that UI does not serve EditForth. Either run **`mlx_lm.server`**
(below) or start **LM Studio → Local Server** (Developer) on port **1234** with
the model loaded.

Prefer **`python -m mlx_lm.server`** after activating your MLX venv (the bare
`mlx_lm.server` command only works when that venv’s `bin` is on `PATH`):

```bash
source ~/mlx-forth-venv/bin/activate
python -m mlx_lm.server \
  --model ~/.lmstudio/models/lmstudio-community/Qwen2.5-Coder-7B-Instruct-MLX-4bit \
  --host 127.0.0.1 \
  --port 1234
```

Leave that Terminal window open. In Ask Forth, pick **Local mlx :1234** (Base
URL `http://127.0.0.1:1234/v1`, API key often `local`, Model = the same on-disk
path or whatever `/v1/models` lists). Adjust the `--model` path if your weights
live elsewhere.

To stop a runaway generation: use Ask Forth **Stop** (cancels EditForth’s
request), then stop the Terminal server with **Ctrl+C**, or quit / unload in LM
Studio if that app was serving.

Ask / Agent Enhance Reply request up to **8192** completion tokens
(`max_tokens` on OpenAI-compatible; `options.num_predict` on Ollama) so long
Forth listings are less likely to stop mid-definition. Turn **Include web
search** off for “write me a program” prompts unless you need live web hits.

To **fine-tune** a local model for 64Forth style (MLX → Ollama), see repo root
**`FORTH-FINETUNE.md`** — that is separate from the xAI API.

## Basic workflow

1. Show Ask Forth: trailing **sidebar** button on the tab bar, **View → Show
   Ask Forth**, or **⌥⌘A**. Hide the same way (or the sidebar button in the
   panel header) while you edit results in `AskForth-N.fth`. Hover the **info**
   icon beside the title for a short how-to. Use **Undock** to float Ask Forth
   in its own window (**Dock** returns it to the trailing inspector).  
2. Type a question in **Prompt** (paste editor text if needed).  
2a. While **Ask** or **Agent Enhance Reply** is running, click **Stop** (or
    press Escape) to cancel EditForth’s in-flight request. Status shows
    **Stopped.** If a local server keeps generating on its own, unload the
    model or stop that server separately. If the same paragraph or an
    80-character run is repeated (including wrapped lines in one note), Ask
    Forth stops on its own, keeps the first copy, and sets the status to
    **Repeated text cut. The first copy was kept.** Review drops a
    replacement program after the notes, keeps those notes, and sets the
    status to **Replacement program dropped. The notes were kept.**
3. Optionally leave **Include Library context** on (default folder
   **`~/Documents/EditForth/Library/Sample`**; **Library…** to change).  
4. Optionally leave **Fetch URLs in Prompt** on. If the Prompt contains
   `http://` or `https://` links, EditForth fetches those pages (plain text /
   HTML stripped), caps the excerpts, and adds them to the model context before
   Ask / Agent Enhance Reply.  
5. Optionally turn on **Include web search** (default **off**). EditForth
   searches the web (DuckDuckGo Lite, no API key) using the Prompt text and
   adds top hit titles, URLs, and snippets to the model context.  
6. Optionally turn on **Tool agent** (default **off**). The model may call
   `stack_effect`, `web_search`, `fetch_url`, `library_search`,
   `search_reference`, or `ask_user` before answering (needs a
   tools-capable model such as `gemma4:e4b`). `stack_effect` traces a
   definition or a fragment from an empty data stack. `ask_user` asks
   one question, with two or three choices, when the request is too
   broad. Slower; use **Show Agent Transcript** to see tool steps. When
   Tool agent is on, automatic URL fetch / web search are skipped.
   The circled i at the end of **Include Library context**, **Fetch URLs
   in Prompt**, **Include web search**, and **Tool agent** opens that
   option's note.  
7. Click **Ask** (below the Prompt, on the right). The first Ask creates
   **`~/Documents/EditForth/AskForth/AskForth-N.fth`**. Later Asks keep that
   file until **New session**. The host writes an F-PC block-comment header
   (`\\` … `{`) with the active **model**, **temperature**, **context window**,
   **thinking** (Ollama profiles), checked options, and a **Prompt N:**
   block (the prompt text and the reference path, if any). The model reply
   streams into the section after
   `\ --- live ---`. Earlier live text is kept above that marker, each line
   prefixed with `\ `, so INCLUDE loads only the newest section. The host
   wraps that live reply near 80 columns. A line already that short stays.
   A `\` comment continues as a comment. A `."` string stays on one line. A
   quoted phrase that fits stays together. A token longer than 80 columns
   stays one line. **Output folder**, beside Prompt, opens
   `~/Documents/EditForth/AskForth`.  
7a. **Reference** is a menu of file tabs already open in the editor, or (none).
    Ask sends the lines around that file's caret, not the whole file, and
    does not write the file. With Tool agent on, `search_reference` can
    look up other lines. Changing the menu does not start a new session.  
7b. **New session** keeps the old file and the next Ask creates the next
    `AskForth-N.fth`. Save As, rename, or a missing session file does the same:
    the next Ask does not follow the renamed tab. **Recent** reopens an
    older `AskForth-N.fth` (labeled by its first prompt) and the next Ask
    continues that file. **Previous draft** makes the last commented-out
    section the live Forth and comments out the section that was live.  
7c. **Skill** is `(none)`, **Explain**, **Word**, **Review**, or **Port**.
    The menu stays to the right of the word Skill when the panel is narrow.
    A space sits between that menu and the circled i. The circled i explains
    each one. `(none)` adds no
    extra instruction set. **Explain** describes the Forth and its stack
    effects. **Word** writes small loadable definitions, each one job, with
    a stack comment. **Review** comments
    on the reference file. **Port** writes the request in EditForth /
    64Forth style. A prompt that starts with `/explain`, `/word`,
    `/review`, or `/port` uses that skill for the one Ask. The text lives
    in `Library/AskForth/<skill>.txt` (the user copy under
    `~/Documents/EditForth/Library/AskForth/` wins).  
7d. Every Ask includes `~/Documents/EditForth/AskForth/INSTRUCTIONS.txt`
    when that file has text. The first Ask creates it from the built-in
    rules if it is missing. Edit that file to change the rules. A follow-up
    keeps the last three prompts in full and one line for each older
    prompt. A long live section keeps its end. When a follow-up cuts an
    older prompt or the live section, the model also receives a session
    checkpoint: the original objective, the cut request text, definitions
    that were in the omitted Forth, failing agent notes, and the exact
    error text stored on those notes. A caret excerpt longer than about
    8,000 characters keeps its start. When one of those is cut, or the
    instruction file is cut, the status line says `· context clipped`.
    Sending a caret window of a large file is the usual case and does
    not set that note.  
8. Click **Agent Enhance Reply** to test the live section in a headless
   `EditForth --agent` run (Library **Autoload** on). The transcript stays in
   the panel. A run that ends `DONE (ok)` with an empty data stack leaves
   the live section as it is. The same kernel error as the previous
   enhance also leaves the live section, and the status line names that
   error. Any other result is sent back to the model, which rewrites the
   live section from the printed error, in one fenced Forth block. The header
   records the last `status=`, stack depth, and error text.  
9. Hand-edit the live section as needed, then use the status-strip **INCLUDE**
   button to load the session file into the live companion. INCLUDE still sends
   `ANEW <stem>_MODULE` for that file.

Clear the Prompt before a follow-up. The earlier prompt is already in the
session file.

## Agent Enhance Reply (64Forth Agent)

This is the improve-answer button. It does **not** type into the live Forth
console.

1. **Eval** — take the live section (the text after `\ --- live ---`) and run
   it in a fresh `EditForth --agent` with Autoload. Autoload output and errors
   go to the agent transcript.  
2. **Keep or enhance** — a transcript that ends `DONE (ok)` with data-stack
   depth 0 keeps the live section and records the note in the header. The
   same non-zero status and the same error text as the previous enhance
   also keep the live section. Otherwise the transcript and the previous
   live text go back to the model. The host comments out the previous live
   section and writes the new Forth after `\ --- live ---`. The model is
   told to fix the printed error and to stop after one fenced Forth block.

Turn on **Show Agent Transcript** (beside the button) if you want to read the
eval output. The transcript is not pasted into the file. For loading into your
real session, edit the live section and use **INCLUDE**.

## Library context

Library search does **not** send the whole tree. It includes only the top
excerpts from `.fth` / `.txt` / `.md` / `.swift` files. Default folder:
**`Library/Sample`**.

Use **Library…** to point at another folder and to choose **Retrieve mode**.
The circled i to the right of **Hybrid** explains the three modes:

- **Hybrid** (default) — Blends local **nomic-embed-text** similarity with
  keyword scores
- **Semantic** — Embedding search only
- **Keyword** — Original token scoring only

Status notes look like `· Library 8 hybrid: …`. If the embed index is missing
or Ollama embeddings fail, Ask falls back to keyword and the status says so
(`keyword (no embed index)`).

For EditForth app / UI / debugger questions, choose the EditForth project root
(or `Editor/`) so Ask can see Swift sources and Docs. Heavy folders (`.git`,
`DerivedData`, `finetune`, `Build`, `.build`, `xcuserdata`, `Pods`,
`node_modules`, model weights) are skipped. Ask Forth session files
(`AskForth/AskForth-N.fth`) are skipped too, so an earlier review is not
fed back as Library source.

In addition, when your folder is under **Library**, Ask Forth also searches
**`System/Reference/`**, which holds plain-text chapters of the **Forth 2012
Standard** (from forth-standard.org / Forth 200x HTML). That way stack effects
and standard word meanings can appear in Library context even when the main
folder is Sample. Interactive standard: https://forth-standard.org/

When Library excerpts are present, Ask Forth tells the model to treat them as
authoritative for word names and stack effects, cite `path:line` when helpful,
and say **Not found in the provided Library context** instead of inventing
APIs. If Library search returns no hits, the model is instructed to avoid
fabricating stack effects.

For app-source questions, turn **Fetch URLs in Prompt** off so the model stays
on local excerpts instead of inventing generic shortcuts from the web.

### Library embeddings (`nomic-embed-text`)

**Chat model ≠ embedding model.** Profiles (gemma / Qwen / SpaceXAI / mlx)
write the answer. Hybrid and Semantic retrieve call local Ollama
**`nomic-embed-text`** (~274 MB, 768-dimensional vectors) only to find relevant
Library chunks — even when chat uses SpaceXAI or `mlx_lm.server` on port 1234.

**First-run (automatic)**

The DMG does **not** ship an embed index. When you open Ask Forth with Library
on and **Hybrid/Semantic**:

1. If Ollama is running and **`nomic-embed-text`** is missing, EditForth
   **auto-pulls** it via Ollama’s API (~274 MB; progress in the setup banner /
   status).  
2. EditForth then **builds the Library index in the background** (Sample +
   always Reference). A full first build can take ~30+ seconds.  
3. **Ask does not wait** for that first build — it uses **keyword** Library
   retrieve until the index is ready, then later Asks use Hybrid/Semantic.

You can also use Library… → **Prepare…** (pull + index) or **Rebuild Index…**
(full re-embed). Manual pull is still fine:

```bash
ollama pull nomic-embed-text
```

Index file:

`~/Library/Application
Support/EditForth/AskForthEmbedIndex/library-embed-v1.json`

Typical Sample + Reference size is on the order of hundreds of chunks and a
few–tens of MB on disk (not gigabytes).

**When the index updates**

- **Automatic background:** on Ask Forth open, after Library… Save when the
  folder/files drift, and when Ask notices a stale index (kicks prepare; does
  not block the reply).  
- **Manual:** **Prepare…** or **Rebuild Index…**.  
- Incremental updates reuse unchanged files by mtime/size.

**Stack-effects cheat sheet**

`System/Reference/Stack-effects-cheatsheet.txt` lists stack comments and
64Forth idioms models often invent wrong (`COMPARE` vs `=`, `TYPE`,
`CMOVE`/`MOVE`, file `ior`, `DO` limits, record buffers). It is indexed with
the other Reference text — do not `INCLUDE` it.

**What this improves**

- Paraphrased questions (“compare two counted strings”) still surface ANS
  glossary stack effects (`COMPARE`, `MOVE`, `TYPE`, …) from Reference and the
  cheat sheet  
- Fewer invented stack diagrams when the right excerpt is in context  
- Still pair with **Agent Enhance Reply** for a live run of the reply.
  Embeddings find sources. They do not simulate the kernel. The
  [stack check](#stack-check) traces colon definitions.

## Stack check

**2.7.4.** Ask Forth traces colon definitions before the chat model writes
the reply. The trace is deterministic. It is not a trained model, and it
does not replace Ollama or an OpenAI-compatible profile.

Each colon definition starts from an empty data stack. An underflow is an
input. The first missing item is top of stack, so `SWAP` with nothing under
it is `( x1 x2 -- x2 x1 )`. An unknown word is not `( -- )`.

On **Ask**, EditForth looks in three places, in this order, and uses the
first text that contains a closed colon definition:

1. The **Prompt**.
2. The earlier text in the session file.
3. The open **Reference**, when that tab is `.fth`, `.fs`, or `.f`.

Those three are checked separately. They are not joined first. A question
with no colon definition, such as "what does DUP do?", produces no trace.

The trace is a comment list at the end of the question. A line marked
`copy` is balanced. Repeat that `( before -- after )`. A line marked
`not inferred` has no trustworthy comment. Say that. Do not invent a
different comment for that definition. The chat model still writes every
paragraph of the answer. The stack check only supplies the list.

**Include Library context** still adds excerpts. A traced comment for that
definition wins over a Library excerpt. The session header records
`Stack model: on`. The status line shows `· Stack model` when a trace was
attached.

The report stops at the first 50 definitions, or about 7,000 characters.
`EXECUTE`, `CATCH`, an unbalanced `IF`, a return-stack item still held at
`;`, and a word that was not inferred stay unmarked. A later word that
calls one of those stays unmarked too. The float stack is not checked.
`LOCALS|` takes the leftmost name from the top of the stack. `{:` … `:}`
takes the last name from the top. A comment token `ud` or `d` is two cells.

**Agent Enhance Reply** still runs the live section. A clean run with an
empty data stack keeps that section. The stack check does not replace
that run.

A definition is one job, named as a verb, with `( before -- after )` right
after the name. Lasting state is a `VARIABLE`. Locals are `{: name :}`.
That is the declaration and is complete. Those values are not on the return
stack. Every `IF` and `ELSE` ends with `THEN`. `DO` is
`( limit start -- )`: `5 0 DO` counts 0 through 4, and `0 n DO` runs once.
`?DO` skips when start and limit are equal. A word calls itself with
`RECURSE`. `UNLOOP` drops the DO limit and index. `EXIT` then pops the
locals frame. `UNLOOP EXIT` in a word with `{: :}` is correct. Flag a
`>R` cell that is still on the return stack when a word with `{: :}`
reaches `EXIT`. These rules are in the skill files and in
`AskForth/INSTRUCTIONS.txt`. A review writes one short note per issue
and then stops. Write no note about how a local is declared.

With **Tool agent** on, the model may call `stack_effect` on a definition
it is about to write, or on a fragment such as `DUP +`. A fragment is one
word, traced from an empty stack.

## Stack Picture

**Chat** and **Stack Picture** share the Ask Forth panel. The switch is
under the title. Chat is the prompt, the model, and the agent.

Stack Picture follows the caret in the selected Forth buffer, or in the
split pane when that pane has the caret. `.fth`, `.fs`, `.f`, and an
untitled buffer are Forth. Other files are not.

The left side is the data stack after the word just before the caret.
Names read bottom to top, and the top of stack is the rightmost name.
The trace starts at the beginning of that colon definition, from an empty
stack. A caret in the middle of a word stops before that word.

The right side lists catalog words whose inputs match that stack. A word
that consumes more of the stack is listed first. The letters already typed
keep only the names that start with them. The list does not insert text.

An unknown word, `EXECUTE`, `CATCH`, or a path that does not continue
clears the list. Control-flow words, `?DUP`, `PICK`, `ROLL`, the
return stack, floats, and defining words such as `VARIABLE` are not in
the catalog, so they are not offered.

## Fetch URLs in Prompt

When enabled (default), Ask and Agent Enhance Reply:

1. Scan the **Prompt** for up to four `http`/`https` URLs, download each page,
   strip HTML to text, and include capped excerpts.  
2. **Auto-boost from forth-standard.org** when the Prompt looks like a word
   lookup — e.g. `` `OPEN-FILE` ``, “what does DUP do”, or a short prompt that
   names a standard word. EditForth resolves words via
   `System/Reference/Forth-2012-word-urls.json` and fetches the live standard
   page (up to three words).

Status notes look like `· Web 1 page(s) · Standard DUP`. Turn the toggle off to
stay fully offline aside from Ollama itself.

## Include web search

Default **off** (extra network use). When on, Ask and Agent Enhance Reply:

1. Derive a short query from the Prompt (URLs stripped, whitespace collapsed).  
2. POST to DuckDuckGo Lite, parse the top hits (title, URL, snippet), and
   inject a capped block into the model context.  
3. Write `\ Web search: …` comment lines into the AskForth file for
   auditability.

Status notes look like `· Search 5 hit(s)`. If DuckDuckGo challenges or returns
nothing, Ask continues without search context (`· Search: …`). No API key. A
Keychain-backed Brave/Bing backend can come later if Lite becomes unreliable.

## Tool agent

Default **off**. When on, Ask and Agent Enhance Reply run an Ollama **tool
loop** (up to four rounds):

- `stack_effect` — Trace a definition or a fragment from an empty data
  stack. A line marked `copy` is the comment to repeat. A line marked
  `not inferred` is not a guess.
- `web_search` — DuckDuckGo Lite search → titles / URLs / snippets
- `fetch_url` — Fetch one http(s) page → plain text excerpt
- `library_search` — Library (+ Reference) excerpts via keyword / hybrid /
  semantic retrieve
- `search_reference` — lines in the open reference file that match a
  query, with line numbers. The file is not modified.
- `ask_user` — one question per Ask, with up to three short choices. The
  panel waits. The question and the answer are stored as the next
  `\ Prompt N:` block. Stop cancels the Ask.

Status notes look like `· Tools 2 call(s)/2 round(s)`. The AskForth file gets
`\ Tool agent:` audit lines. Turn on **Show Agent Transcript** to read
`→ tool(…)` / `← …` steps. Automatic **Fetch URLs** / **Include web search**
are disabled while Tool agent is on (the model calls those tools itself).
Passive **Include Library context** still runs when enabled.

## Web browser tab

**View → Open Web Page** (⇧⌘L) opens an embedded browser tab on
[forth-standard.org](https://forth-standard.org/) and focuses the address field
— no URL dialog. Type a URL (`gforth.org`) or a search (`OPEN-FILE Forth`) and
press Return / **Go** (searches use DuckDuckGo). Use **Back** / **Forward**,
follow links in-page, and **Send to Ask Forth** to append the current URL to
the Prompt. More ideas: repo root `ASKFORTHMORE.md`.

## Streaming

Ask and Enhance stream into the editor tab as tokens arrive. Status / the
**Ask** button show **Streaming…** once text starts. The host wraps the
body written to `AskForth-N.fth` near 80 columns. Existing newlines are
kept. Lines are not joined. A break is a space outside a Forth string. A
token with no space stays one line. A `."` string stays one line. A `\`
comment continues on the next line as a comment.

## Related

- Headless eval details: [Agent-channel.md](Agent-channel.md)  
- Roadmap note: repo root `ROADMAP.md` §5  
