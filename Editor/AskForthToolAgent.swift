//
//  AskForthToolAgent.swift
//  EditForth
//
//  Opt-in tool loop for Ask Forth: stack_effect, web_search, fetch_url,
//  library_search, search_reference, and one ask_user question.
//

import Foundation

enum AskForthToolAgent {
    static let maxRounds = 4
    static let maxToolResultChars = 6_000

    static let toolDefinitions: [LLMToolDefinition] = [
        LLMToolDefinition(
            name: "stack_effect",
            description: "Trace a Forth colon definition or fragment from an empty data stack. An underflow is an input. Returns comments marked copy, or not inferred. Call this before writing a stack comment. Copy a comment marked copy. Do not invent a different ( before -- after ).",
            parametersJSONSchema: [
                "type": "object",
                "properties": [
                    "source": [
                        "type": "string",
                        "description": "A colon definition, or a fragment such as DUP SWAP +"
                    ]
                ],
                "required": ["source"]
            ]
        ),
        LLMToolDefinition(
            name: "web_search",
            description: "Search the web (DuckDuckGo Lite) and return top hit titles, URLs, and snippets. Use when you need current docs or examples not in Library.",
            parametersJSONSchema: [
                "type": "object",
                "properties": [
                    "query": [
                        "type": "string",
                        "description": "Search query, e.g. Forth OPEN-FILE stack effect"
                    ]
                ],
                "required": ["query"]
            ]
        ),
        LLMToolDefinition(
            name: "fetch_url",
            description: "Fetch one http(s) page and return plain text (HTML stripped, capped). Use for a specific documentation URL.",
            parametersJSONSchema: [
                "type": "object",
                "properties": [
                    "url": [
                        "type": "string",
                        "description": "Full http or https URL to fetch"
                    ]
                ],
                "required": ["url"]
            ]
        ),
        LLMToolDefinition(
            name: "library_search",
            description: "Search the configured Library folder (and Reference when under Library) for matching .fth/.txt/.md/.swift excerpts via keyword/hybrid/semantic retrieve. Prefer this for local samples, docs, app source, Forth 2012 stack effects, and standard word meanings before inventing APIs.",
            parametersJSONSchema: [
                "type": "object",
                "properties": [
                    "query": [
                        "type": "string",
                        "description": "Forth words or topic to find in Library"
                    ]
                ],
                "required": ["query"]
            ]
        ),
        LLMToolDefinition(
            name: "search_reference",
            description: "Search the read-only reference file already open in the editor. Returns matching lines with line numbers. Use this for a word or phrase that is not in the caret excerpt. Does not modify the file.",
            parametersJSONSchema: [
                "type": "object",
                "properties": [
                    "query": [
                        "type": "string",
                        "description": "Text to find in the reference file"
                    ]
                ],
                "required": ["query"]
            ]
        ),
        LLMToolDefinition(
            name: "ask_user",
            description: "Ask the user one question before writing Forth, when the request is too broad to answer (buffer size, file versus memory, vocabulary). Provide 2 or 3 short options. Call this at most once per Ask, then write the reply from the user's answer. Do not call it for a request that is already specific.",
            parametersJSONSchema: [
                "type": "object",
                "properties": [
                    "question": [
                        "type": "string",
                        "description": "One short question"
                    ],
                    "options": [
                        "type": "array",
                        "items": ["type": "string"],
                        "description": "Two or three short choices"
                    ]
                ],
                "required": ["question", "options"]
            ]
        )
    ]

    /// Extra system guidance when tools are enabled.
    static func systemAddon() -> String {
        """
        You may call tools when they help answer accurately: stack_effect, web_search, fetch_url, library_search, search_reference, ask_user.
        You may call stack_effect to check a definition you are about to write. Pass the colon definition, or a fragment such as DUP +. Copy a comment marked copy. If the result says not inferred, say so instead of guessing a stack comment.
        Prefer library_search for local Sample/Reference knowledge (including Forth-2012 stack effects); use web_search or fetch_url only when Library is insufficient.
        search_reference reads only the open reference file. Use it when the caret excerpt does not contain the word you need.
        If the request is too broad to write Forth, call ask_user once with 2 or 3 options, wait for the answer, then write the reply. Do not call ask_user more than once.
        After tools return, ground the answer in tool and Library results. Do not invent tool results, word names, or stack diagrams. A Stack model result overrides a Library excerpt for that definition.
        If library_search returns nothing useful, say so rather than fabricating 64Forth APIs.
        """
    }

    struct RunResult: Sendable {
        var answer: String
        var transcript: String
        var rounds: Int
        var toolCallCount: Int
    }

    /// Multi-round chat with tools; streams only the final text answer via `onDelta`.
    struct ReferenceFile: Sendable {
        var path: String
        var contents: String
    }

    static func run(
        client: LLMClient,
        system: String,
        user: String,
        model: String,
        reference: ReferenceFile?,
        onAskUser: @escaping @Sendable (String, [String]) async throws -> String,
        onStatus: @escaping (String) -> Void,
        onDelta: @escaping @Sendable (String) async -> Void
    ) async throws -> RunResult {
        var messages: [LLMChatMessage] = [
            .system(system + "\n" + systemAddon()),
            .user(user)
        ]
        var transcriptLines: [String] = []
        var toolCallCount = 0
        var rounds = 0
        var askedUser = false

        for round in 1...maxRounds {
            rounds = round
            // Module default isolation is MainActor — no await needed for sync status updates.
            onStatus("Tool agent round \(round)…")
            let reply = try await client.chat(
                messages: messages,
                tools: toolDefinitions,
                model: model,
                stream: false,
                onDelta: { _ in }
            )

            if let calls = reply.toolCalls, !calls.isEmpty {
                messages.append(reply)
                for call in calls {
                    toolCallCount += 1
                    let argSummary = summarizeArgs(call.argumentsJSON)
                    transcriptLines.append("→ \(call.name)(\(argSummary))")
                    onStatus("Tool: \(call.name)…")
                    let resultText: String
                    if call.name == "ask_user" && askedUser {
                        resultText = "Only one question is allowed for this Ask. Write the reply from the user's earlier answer."
                    } else {
                        resultText = try await execute(call: call, reference: reference, onAskUser: onAskUser)
                        if call.name == "ask_user" && resultText.hasPrefix("User answered:") {
                            askedUser = true
                        }
                    }
                    let capped = String(resultText.prefix(maxToolResultChars))
                    let preview = capped
                        .replacingOccurrences(of: "\n", with: " ")
                        .trimmingCharacters(in: .whitespacesAndNewlines)
                    transcriptLines.append("← \(String(preview.prefix(160)))\(preview.count > 160 ? "…" : "")")
                    messages.append(.tool(name: call.name, content: capped, toolCallID: call.id))
                }
                continue
            }

            // Final answer — stream for UI parity with plain Ask.
            let content = reply.content.trimmingCharacters(in: .whitespacesAndNewlines)
            if content.isEmpty {
                throw LLMClientError.emptyResponse
            }
            await onDelta(content)
            return RunResult(
                answer: content,
                transcript: transcriptLines.joined(separator: "\n"),
                rounds: rounds,
                toolCallCount: toolCallCount
            )
        }

        // Cap hit: one more turn without tools to force an answer.
        onStatus("Tool agent finishing…")
        messages.append(.user("Tool budget exhausted. Answer now using the tool results already provided. Do not call tools."))
        let final = try await client.chat(
            messages: messages,
            tools: nil,
            model: model,
            stream: true,
            onDelta: onDelta
        )
        let content = final.content.trimmingCharacters(in: .whitespacesAndNewlines)
        if content.isEmpty { throw LLMClientError.emptyResponse }
        transcriptLines.append("(stopped after \(maxRounds) tool rounds)")
        return RunResult(
            answer: content,
            transcript: transcriptLines.joined(separator: "\n"),
            rounds: rounds,
            toolCallCount: toolCallCount
        )
    }

    /// Audit comment lines for the AskForth file.
    static func auditCommentLines(transcript: String, toolCallCount: Int) -> [String] {
        guard toolCallCount > 0 else { return [] }
        var lines = ["\\ Tool agent: \(toolCallCount) call(s)"]
        for raw in transcript.split(separator: "\n", omittingEmptySubsequences: false) {
            let s = String(raw)
            if s.hasPrefix("→ ") {
                lines.append("\\   \(s)")
            }
        }
        return lines
    }

    // MARK: - Execute

    private static func execute(
        call: LLMToolCall,
        reference: ReferenceFile?,
        onAskUser: @escaping @Sendable (String, [String]) async throws -> String
    ) async throws -> String {
        let args = parseArgs(call.argumentsJSON)
        switch call.name {
        case "web_search":
            let query = stringArg(args, "query") ?? ""
            guard !query.isEmpty else { return "Error: missing query" }
            let result = await AskForthWebSearch.search(prompt: query)
            if result.isEmpty {
                return result.error.map { "Search error: \($0)" } ?? "No search hits."
            }
            return result.contextBlock(maxChars: maxToolResultChars)

        case "fetch_url":
            let urlText = stringArg(args, "url") ?? ""
            guard let url = URL(string: urlText),
                  let scheme = url.scheme?.lowercased(),
                  scheme == "http" || scheme == "https" else {
                return "Error: invalid http(s) URL"
            }
            let fetched = await AskForthURLFetch.fetchExcerpts(urls: [url])
            if fetched.isEmpty {
                let err = fetched.errors.first?.message ?? "empty"
                return "Fetch error: \(err)"
            }
            return fetched.contextBlock(maxChars: maxToolResultChars)

        case "stack_effect":
            let source = stringArg(args, "source") ?? ""
            return ForthStackEffect.toolResult(source: source)

        case "library_search":
            let query = stringArg(args, "query") ?? ""
            guard !query.isEmpty else { return "Error: missing query" }
            let settings = ForthLibraryRAGSettings.load()
            // Hybrid/semantic may call Ollama /api/embed; keyword stays local.
            let rag = await ForthLibraryRAG.retrieveAsync(
                for: query,
                settings: settings,
                embedClient: AskForthEmbeddingClient()
            )
            if rag.isEmpty {
                return "Library: no hits for “\(query)” (\(settings.retrieveMode.statusLabel))."
            }
            return rag.contextBlock(maxChars: min(settings.maxChars, maxToolResultChars))

        case "search_reference":
            let query = stringArg(args, "query") ?? ""
            guard let reference else { return "No reference file is selected." }
            return AskForthSession.searchReference(query: query, path: reference.path, contents: reference.contents)

        case "ask_user":
            let question = String((stringArg(args, "question") ?? "").prefix(500))
                .trimmingCharacters(in: .whitespacesAndNewlines)
            guard !question.isEmpty else { return "Error: missing question" }
            var options: [String] = []
            var seen = Set<String>()
            for raw in stringList(args, "options") {
                let option = String(raw.trimmingCharacters(in: .whitespacesAndNewlines).prefix(80))
                if option.isEmpty || seen.contains(option) { continue }
                seen.insert(option)
                options.append(option)
                if options.count == 3 { break }
            }
            let answer = try await onAskUser(question, options)
            let clean = answer.trimmingCharacters(in: .whitespacesAndNewlines)
            if clean.isEmpty { return "The user did not answer." }
            return "User answered: \(clean)"

        default:
            return "Error: unknown tool \(call.name)"
        }
    }

    private static func parseArgs(_ json: String) -> [String: Any] {
        let trimmed = json.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty,
              let data = trimmed.data(using: .utf8),
              let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            return [:]
        }
        return obj
    }

    private static func stringList(_ args: [String: Any], _ key: String) -> [String] {
        if let list = args[key] as? [String] { return list }
        if let list = args[key] as? [Any] {
            return list.compactMap { item in
                if let text = item as? String { return text }
                if let number = item as? NSNumber { return number.stringValue }
                return nil
            }
        }
        if let text = args[key] as? String {
            return text.split(separator: ",").map { String($0).trimmingCharacters(in: .whitespaces) }
        }
        return []
    }

    private static func stringArg(_ args: [String: Any], _ key: String) -> String? {
        if let s = args[key] as? String { return s }
        if let n = args[key] as? NSNumber { return n.stringValue }
        return nil
    }

    private static func summarizeArgs(_ json: String) -> String {
        let args = parseArgs(json)
        if args.isEmpty { return json.isEmpty ? "" : String(json.prefix(80)) }
        let parts = args.keys.sorted().compactMap { key -> String? in
            guard let v = stringArg(args, key) else { return "\(key)=…" }
            let short = v.count > 60 ? String(v.prefix(60)) + "…" : v
            return "\(key)=“\(short)”"
        }
        return parts.joined(separator: ", ")
    }
}
