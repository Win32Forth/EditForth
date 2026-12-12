//
//  AskForthHeadless.swift
//  EditForth
//
//  CLI for Ask Forth so an agent can set the same knobs as the panel and
//  run a prompt without the GUI. Same stack model, skill files, Library RAG,
//  repetition cut, and Review rewrite drop as a panel Ask.
//
//  EditForth --askforth --skill review --reference FILE --prompt TEXT
//

import Foundation

enum AskForthHeadless {
    static var isRequested: Bool {
        CommandLine.arguments.contains("--askforth")
    }

    static func runAndExit() -> Never {
        // A semaphore wait on main parks the Swift cooperative pool, so Task
        // never starts. Keep GCD running and exit from the detached task.
        Task.detached {
            let code = await run()
            Foundation.exit(code)
        }
        dispatchMain()
    }

    static func run() async -> Int32 {
        let parsed = parseArgs(CommandLine.arguments)
        if parsed.help {
            printHelp()
            return 0
        }
        if let err = parsed.error {
            FileHandle.standardError.write(Data("Ask Forth: \(err)\n".utf8))
            printHelp()
            return 1
        }
        do {
            return try await execute(parsed)
        } catch {
            FileHandle.standardError.write(Data("Ask Forth: \(error.localizedDescription)\n".utf8))
            return 1
        }
    }

    // MARK: - Args

    fileprivate struct Parsed {
        var help = false
        var error: String?
        var prompt = ""
        var promptFile: String?
        var reference: String?
        var skill: AskForthSkill = .review
        var model: String?
        var temperature: Double?
        var contextTokens: Int?
        var thinking: Bool?
        var seed: Int?
        var library: String?
        var includeLibrary = true
        var retrieve: ForthLibraryRetrieveMode?
        var maxSnippets: Int?
        var contextLines: Int?
        var maxChars: Int?
        var instructionsPath: String?
        var outPath: String?
        var dumpPrompt = false
        var dumpStack = false
        var repeatCount = 1
    }

    private static func parseArgs(_ argv: [String]) -> Parsed {
        var p = Parsed()
        var i = 1
        func takeValue(_ name: String) -> String? {
            i += 1
            guard i < argv.count else {
                p.error = "\(name) needs a value"
                return nil
            }
            return argv[i]
        }
        while i < argv.count {
            let a = argv[i]
            switch a {
            case "--askforth":
                i += 1
            case "-h", "--help", "-help":
                p.help = true
                i += 1
            case "--prompt":
                if let v = takeValue(a) { p.prompt = v }
                i += 1
            case "--prompt-file":
                p.promptFile = takeValue(a)
                i += 1
            case "--reference", "-r":
                p.reference = takeValue(a).map { ($0 as NSString).expandingTildeInPath }
                i += 1
            case "--skill":
                if let v = takeValue(a) {
                    if let skill = AskForthSkill(rawValue: v.lowercased()) {
                        p.skill = skill
                    } else {
                        p.error = "unknown skill \(v) (explain, word, review, port)"
                    }
                }
                i += 1
            case "--model", "-m":
                p.model = takeValue(a)
                i += 1
            case "--temperature", "-t":
                if let v = takeValue(a) {
                    if let d = Double(v) { p.temperature = d }
                    else { p.error = "bad temperature \(v)" }
                }
                i += 1
            case "--ctx", "--context":
                if let v = takeValue(a) {
                    if let n = Int(v) { p.contextTokens = n }
                    else { p.error = "bad context window \(v)" }
                }
                i += 1
            case "--think":
                p.thinking = true
                i += 1
            case "--no-think":
                p.thinking = false
                i += 1
            case "--seed":
                if let v = takeValue(a) {
                    if let n = Int(v) { p.seed = n }
                    else { p.error = "bad seed \(v)" }
                }
                i += 1
            case "--library":
                p.library = takeValue(a).map { ($0 as NSString).expandingTildeInPath }
                i += 1
            case "--no-library":
                p.includeLibrary = false
                i += 1
            case "--retrieve":
                if let v = takeValue(a) {
                    if let mode = ForthLibraryRetrieveMode(rawValue: v.lowercased()) {
                        p.retrieve = mode
                    } else {
                        p.error = "unknown retrieve mode \(v) (keyword, semantic, hybrid)"
                    }
                }
                i += 1
            case "--max-snippets":
                if let v = takeValue(a) {
                    if let n = Int(v) { p.maxSnippets = n }
                    else { p.error = "bad max-snippets \(v)" }
                }
                i += 1
            case "--context-lines":
                if let v = takeValue(a) {
                    if let n = Int(v) { p.contextLines = n }
                    else { p.error = "bad context-lines \(v)" }
                }
                i += 1
            case "--max-chars":
                if let v = takeValue(a) {
                    if let n = Int(v) { p.maxChars = n }
                    else { p.error = "bad max-chars \(v)" }
                }
                i += 1
            case "--instructions":
                p.instructionsPath = takeValue(a).map { ($0 as NSString).expandingTildeInPath }
                i += 1
            case "-o", "--out":
                p.outPath = takeValue(a).map { ($0 as NSString).expandingTildeInPath }
                i += 1
            case "--dump-prompt":
                p.dumpPrompt = true
                i += 1
            case "--dump-stack":
                p.dumpStack = true
                i += 1
            case "--repeat":
                if let v = takeValue(a) {
                    if let n = Int(v), n >= 1 { p.repeatCount = min(n, 20) }
                    else { p.error = "bad repeat \(v)" }
                }
                i += 1
            default:
                if a.hasPrefix("-") {
                    p.error = "unknown option \(a)"
                    i += 1
                } else if p.prompt.isEmpty {
                    p.prompt = a
                    i += 1
                } else {
                    p.prompt += " " + a
                    i += 1
                }
            }
        }
        return p
    }

    // MARK: - Run

    private static func execute(_ parsed: Parsed) async throws -> Int32 {
        let referencePath = parsed.reference
        let referenceText: String?
        if let path = referencePath {
            referenceText = try String(contentsOfFile: path, encoding: .utf8)
        } else {
            referenceText = nil
        }

        if parsed.dumpStack {
            if let text = referenceText, let report = ForthStackEffect.report(source: text) {
                print(report)
            } else {
                print("No stack model (need a --reference .fth with closed colon definitions).")
            }
            if !parsed.dumpPrompt { return 0 }
        }

        var prompt = parsed.prompt.trimmingCharacters(in: .whitespacesAndNewlines)
        if let path = parsed.promptFile {
            prompt = try String(contentsOfFile: path, encoding: .utf8)
                .trimmingCharacters(in: .whitespacesAndNewlines)
        }
        if prompt.isEmpty {
            throw LLMClientError.decoding("need --prompt or --prompt-file")
        }

        let profile = AskForthLLMSettings.activeProfile
        let model = parsed.model?.trimmingCharacters(in: .whitespacesAndNewlines)
            .nilIfEmpty ?? profile.model
        let temperature = AskForthLLMSettings.clampTemperature(
            parsed.temperature ?? profile.temperature
        )
        let contextTokens = AskForthLLMSettings.clampContextTokens(
            parsed.contextTokens ?? profile.contextTokens
        )
        let thinking = parsed.thinking ?? profile.thinking

        var ragSettings = ForthLibraryRAGSettings.load()
        if let lib = parsed.library { ragSettings.folderPath = lib }
        if let mode = parsed.retrieve { ragSettings.retrieveMode = mode }
        if let n = parsed.maxSnippets { ragSettings.maxSnippets = n }
        if let n = parsed.contextLines { ragSettings.contextLines = n }
        if let n = parsed.maxChars { ragSettings.maxChars = n }

        let fileHint = referencePath.map { URL(fileURLWithPath: $0).lastPathComponent }
        var system = AIAssistantModel.systemPrompt(fileName: fileHint, continuing: false)
        let instructions = loadInstructions(path: parsed.instructionsPath)
        if !instructions.isEmpty {
            system += "\n\nUser instructions (Documents/EditForth/AskForth/INSTRUCTIONS.txt):\n"
            system += instructions
        }
        let skillText = loadSkill(parsed.skill)
        if !skillText.isEmpty {
            system += "\n\nSkill \(parsed.skill.title):\n" + skillText
        }

        var contextPrefix = ""
        if let path = referencePath, let text = referenceText {
            contextPrefix += numberedReference(path: path, text: text) + "\n\n"
        }
        let stackReport = referenceText.flatMap { ForthStackEffect.report(source: $0) } ?? ""
        if !stackReport.isEmpty {
            // Stack model sits after Library in the GUI; Library is filled next.
        }

        var libraryHadHits = false
        var libraryWasSearched = false
        if parsed.includeLibrary {
            libraryWasSearched = true
            FileHandle.standardError.write(Data("Ask Forth: searching Library…\n".utf8))
            let rag = await ForthLibraryRAG.retrieveAsync(
                for: prompt,
                settings: ragSettings,
                embedClient: AskForthEmbeddingClient(),
                embedProgress: { note in
                    FileHandle.standardError.write(Data("Ask Forth: \(note)\n".utf8))
                }
            )
            if !rag.isEmpty {
                let block = rag.contextBlock(maxChars: ragSettings.maxChars)
                if !block.isEmpty {
                    contextPrefix += block + "\n\n"
                    libraryHadHits = true
                }
            }
        }

        if !stackReport.isEmpty {
            contextPrefix += stackReport + "\n\n"
        }

        system += AIAssistantModel.libraryGroundingAddon(
            searched: libraryWasSearched,
            hasHits: libraryHadHits
        )

        let reminder: String = {
            if libraryHadHits {
                return AIAssistantModel.libraryUserReminderWithHits
            }
            if libraryWasSearched {
                return AIAssistantModel.libraryUserReminderNoHits
            }
            return ""
        }()
        var finalUser = contextPrefix
        if !reminder.isEmpty {
            finalUser += reminder + "\n\n"
        }
        finalUser += "User request:\n" + prompt

        if parsed.dumpPrompt {
            print("=== SYSTEM ===")
            print(system)
            print("=== USER ===")
            print(finalUser)
            return 0
        }

        let client = OllamaClient(
            temperature: temperature,
            contextTokens: contextTokens,
            thinking: thinking,
            seed: parsed.seed
        )
        let reachable = await client.ping()
        guard reachable else {
            throw LLMClientError.unreachable("Ollama is not reachable at 127.0.0.1:11434")
        }

        var lastLive = ""
        for runIndex in 1...parsed.repeatCount {
            if parsed.repeatCount > 1 {
                FileHandle.standardError.write(
                    Data("Ask Forth: run \(runIndex)/\(parsed.repeatCount) \(model) T\(temperature)\n".utf8)
                )
            }
            FileHandle.standardError.write(Data("Ask Forth: asking \(model)…\n".utf8))
            var streamed = ""
            let raw = try await client.completeStreaming(
                system: system,
                user: finalUser,
                model: model
            ) { delta in
                streamed += delta
                FileHandle.standardOutput.write(Data(delta.utf8))
            }
            if !streamed.hasSuffix("\n") {
                FileHandle.standardOutput.write(Data("\n".utf8))
            }
            let source = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            let host = AskForthSession.applyingHostCuts(source, skill: parsed.skill)
            let kept = (host.repetition || host.rewrite) ? host.text : source
            let live = AskForthSession.sanitizeLive(
                kept.trimmingCharacters(in: .whitespacesAndNewlines),
                closeParens: true
            )
            lastLive = live
            if host.rewrite {
                FileHandle.standardError.write(
                    Data("Ask Forth: Replacement program dropped. The notes were kept.\n".utf8)
                )
            } else if host.repetition {
                FileHandle.standardError.write(
                    Data("Ask Forth: Repeated text cut. The first copy was kept.\n".utf8)
                )
            }
            if let out = parsed.outPath, !out.isEmpty, out != "-" {
                let dest = parsed.repeatCount > 1 ? suffixedPath(out, run: runIndex) : out
                try writeSessionFile(
                    path: dest,
                    model: model,
                    temperature: temperature,
                    contextTokens: contextTokens,
                    thinking: thinking,
                    seed: parsed.seed,
                    skill: parsed.skill,
                    includeLibrary: parsed.includeLibrary,
                    rag: ragSettings,
                    reference: referencePath,
                    prompt: prompt,
                    live: live
                )
                FileHandle.standardError.write(Data("Ask Forth: wrote \(dest)\n".utf8))
            }
        }
        _ = lastLive
        return 0
    }

    // MARK: - Session file

    private static func writeSessionFile(
        path: String,
        model: String,
        temperature: Double,
        contextTokens: Int,
        thinking: Bool,
        seed: Int?,
        skill: AskForthSkill,
        includeLibrary: Bool,
        rag: ForthLibraryRAGSettings,
        reference: String?,
        prompt: String,
        live: String
    ) throws {
        var settingLines = [
            "Context window: \(contextTokens)",
            "Thinking: \(thinking ? "on" : "off")",
            "Stack model: on",
        ]
        if let seed {
            settingLines.append("Seed: \(seed)")
        }
        settingLines.append("Skill: \(skill.title)")
        settingLines.append("Instructions: on")
        if includeLibrary {
            settingLines.append("Include Library context: on")
            settingLines.append("Library: \(rag.folderPath)")
            settingLines.append("Retrieve mode: \(rag.retrieveMode.displayName)")
            settingLines.append("Max snippets: \(rag.maxSnippets)")
            settingLines.append("Context lines: \(rag.contextLines)")
            settingLines.append("Max characters: \(rag.maxChars)")
        } else {
            settingLines.append("Include Library context: off")
        }
        settingLines.append("Headless: --askforth")
        let header = AskForthSession.renderHeader(
            model: model,
            temperature: String(format: "%.2f", temperature),
            settingLines: settingLines,
            sessionReference: reference,
            entries: [.prompt(text: prompt, reference: reference)]
        )
        let prefix = AskForthSession.renderPrefix(header: header, archive: "")
        let body = prefix + live + (live.hasSuffix("\n") ? "" : "\n")
        let url = URL(fileURLWithPath: path)
        try FileManager.default.createDirectory(
            at: url.deletingLastPathComponent(),
            withIntermediateDirectories: true
        )
        try body.write(to: url, atomically: true, encoding: .utf8)
    }

    private static func suffixedPath(_ path: String, run: Int) -> String {
        let url = URL(fileURLWithPath: path)
        let stem = url.deletingPathExtension().lastPathComponent
        let ext = url.pathExtension
        let dir = url.deletingLastPathComponent()
        let name = ext.isEmpty ? "\(stem)-\(run)" : "\(stem)-\(run).\(ext)"
        return dir.appendingPathComponent(name).path
    }

    // MARK: - Prompt pieces

    private static func loadSkill(_ skill: AskForthSkill) -> String {
        let url = ForthMenuSupport.userTreeURL
            .appendingPathComponent("Library/AskForth/\(skill.rawValue).txt")
        if let text = try? String(contentsOf: url, encoding: .utf8) {
            let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
            if !trimmed.isEmpty { return trimmed }
        }
        return skill.builtin
    }

    private static func loadInstructions(path: String?) -> String {
        let url: URL
        if let path, !path.isEmpty {
            url = URL(fileURLWithPath: path)
        } else {
            url = ForthMenuSupport.userTreeURL.appendingPathComponent("AskForth/INSTRUCTIONS.txt")
        }
        let raw = (try? String(contentsOf: url, encoding: .utf8)) ?? ""
        return AskForthSession.cappedInstructions(raw).text
    }

    private static func numberedReference(path: String, text: String) -> String {
        let lines = text.split(separator: "\n", omittingEmptySubsequences: false)
        var out = """
        Read-only reference file (never write this file; put suggestions only in the Ask Forth reply):
        Path: \(path)
        Lines 1–\(lines.count) of \(lines.count):

        """
        for (i, line) in lines.enumerated() {
            out += String(format: "%6d| ", i + 1) + String(line) + "\n"
        }
        let shown = AskForthSession.clipHead(
            out,
            cap: AskForthSession.referenceWindowCap,
            note: "\n[truncated — reference continues]"
        )
        return shown.text
    }

    private static func printHelp() {
        let help = """
        Ask Forth headless — same knobs as the panel, no GUI

        EditForth --askforth [options]

        Options:
          --prompt <text>         User prompt (remaining args also join as prompt)
          --prompt-file <path>    Read the prompt from a file
          --reference, -r <path>  Reference .fth (Review uses the whole file)
          --skill <name>          explain | word | review | port (default review)
          --model, -m <tag>       Ollama model (default: active profile)
          --temperature, -t <n>   Sampling temperature (default: profile)
          --ctx <n>               Ollama num_ctx (default: profile)
          --think / --no-think    Ollama think field
          --seed <n>              Ollama options.seed (repeatable when set)
          --library <path>        Library folder (default: saved Library…)
          --no-library            Skip Library RAG
          --retrieve <mode>       keyword | semantic | hybrid
          --max-snippets <n>
          --context-lines <n>
          --max-chars <n>
          --instructions <path>   INSTRUCTIONS.txt (default: Documents/EditForth)
          --dump-stack            Print the stack model and exit
          --dump-prompt           Print system + user messages and exit
          --repeat <n>            Run the same Ask n times (max 20)
          -o, --out <path>        Write an AskForth session file
          -h, --help

        Examples:
          EditForth --askforth --dump-stack -r ~/Documents/EditForth/demo-review.fth
          EditForth --askforth --skill review --no-think --temperature 0.15 \\
            --model qwen3.5:4b --seed 1 --repeat 3 \\
            -r ~/Documents/EditForth/demo-review.fth \\
            --prompt 'Check the counted loop, the IF, the self-call, and the locals.' \\
            -o /tmp/askforth-review.fth

        """
        print(help, terminator: "")
    }
}

private extension String {
    var nilIfEmpty: String? {
        let t = trimmingCharacters(in: .whitespacesAndNewlines)
        return t.isEmpty ? nil : t
    }
}
