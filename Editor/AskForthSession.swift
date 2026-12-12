//
//  AskForthSession.swift
//  EditForth
//
//  Host-owned Ask Forth session file. The model never rewrites the header.
//  Earlier drafts are line-commented so INCLUDE loads only the newest section.
//  `\\` … `{` cannot wrap old drafts: any `{` ends that F-PC block comment.
//

import Foundation

enum AskForthSkill: String, CaseIterable, Identifiable {
    case explain
    case word
    case review
    case port

    var id: String { rawValue }

    var title: String {
        switch self {
        case .explain: return "Explain"
        case .word: return "Word"
        case .review: return "Review"
        case .port: return "Port"
        }
    }

    var slash: String { "/" + rawValue }

    /// Used when Library/AskForth/<skill>.txt is missing.
    var builtin: String {
        switch self {
        case .explain:
            return """
            Explain the Forth in the request. Do not write a new program.
            Name each word, give its stack effect ( before -- after ), and say what it does in a few lines.
            Copy a stack comment marked copy. If a comment is marked not inferred, say so. Do not invent a different comment.
            When Library context is present, use it. If a word is not in that context, say so.
            Flag a tower of stack values, an IF without THEN, a counted loop with limit and start reversed, and a word that calls its own name instead of RECURSE.
            {: name :} is the declaration and is complete. Those values are not on the return stack. Write no note about how a local is declared.
            UNLOOP drops the DO limit and index. EXIT then pops the locals frame. UNLOOP EXIT in a word with {: :} is correct.
            Flag a >R cell that is still on the return stack when a word with {: :} reaches EXIT.
            DO is ( limit start -- ). 5 0 DO counts 0 through 4. 0 n DO runs once.
            A short example belongs in a line comment, not as a new definition to INCLUDE.
            """
        case .word:
            return """
            Write loadable Forth for the request.
            Prefer small words. Each word does one job and is named as a verb.
            Put ( before -- after ) right after the name, before the body.
            When a Stack model block is present, copy a comment marked copy. A line marked not inferred stays not inferred. Do not invent a different comment.
            Do not hold a tower of values across a long word. Lasting state is a VARIABLE. Locals are {: name :}.
            Cells are 64-bit. Prefer CREATE / ALLOT for a buffer.
            Every IF and ELSE ends with THEN. A semicolon does not close IF.
            DO is ( limit start -- ). 5 0 DO counts 0 through 4. 0 n DO runs once. ?DO skips when start and limit are equal.
            A word calls itself with RECURSE. Its own name is not available until the semicolon.
            UNLOOP drops the DO limit and index. EXIT then pops the locals frame. UNLOOP EXIT in a word with {: :} is correct. {: name :} is the declaration and is complete. Those values are not on the return stack.
            Strings are S" ( c-addr u ) or ." text". A bare quote is not a string.
            Put the definitions in one ```forth fence. Keep prose short and outside the fence.
            Match System/Reference and Sample when they were provided.
            """
        case .review:
            return """
            Review the reference file. Do not rewrite it and do not emit a replacement program.
            Comment on stack effects, undefined words, and control flow.
            Copy the ( before -- after ) from a line marked copy. Copy is only that stack comment, not a pass on control flow. If a comment is marked not inferred, say so. Do not invent a different comment.
            Flag a tower of stack values, an IF without THEN, a counted loop with limit and start reversed, and a self-call by name instead of RECURSE.
            {: name :} is the declaration and is complete. Those values are not on the return stack. Write no note about how a local is declared.
            UNLOOP drops the DO limit and index. EXIT then pops the locals frame. UNLOOP EXIT in a word with {: :} is correct. Write no note about UNLOOP EXIT or LEAVE. A word that already has {: name :} and UNLOOP EXIT needs no locals note.
            Flag a >R cell that is still on the return stack when a word with {: :} reaches EXIT.
            DO is ( limit start -- ). 5 0 DO counts 0 through 4. 0 n DO runs once. ?DO skips when start and limit are equal.
            Cite path:line when a line number is available. One short note per issue. Then stop.
            """
        case .port:
            return """
            Port the request to EditForth / 64Forth (ANS-style ITC, 64-bit cells).
            Prefer high-level Forth. Prefer CREATE / ALLOT unless the request asks for ALLOCATE.
            Prefer small words. Each word does one job and is named as a verb.
            Put ( before -- after ) right after the name. Copy a Stack model comment marked copy. A line marked not inferred stays not inferred.
            Do not hold a tower of values across a long word. Lasting state is a VARIABLE. Locals are {: name :}.
            Every IF and ELSE ends with THEN. DO is ( limit start -- ). 5 0 DO counts 0 through 4. 0 n DO runs once.
            A word calls itself with RECURSE. UNLOOP drops the DO limit and index. EXIT then pops the locals frame. UNLOOP EXIT in a word with {: :} is correct. {: name :} is the declaration and is complete. Those values are not on the return stack.
            After boot the search order is FORTH FORTH.
            Name any word you could not map. Do not invent a word name to fill the gap.
            Return loadable Forth in a ```forth fence.
            """
        }
    }

    /// A prompt that starts with `/explain`, `/word`, `/review`, or `/port`
    /// selects that skill for this Ask. The rest of the prompt is the request.
    static func splitPrompt(_ prompt: String) -> (skill: AskForthSkill?, rest: String) {
        let trimmed = prompt.trimmingCharacters(in: .whitespacesAndNewlines)
        for skill in AskForthSkill.allCases {
            let slash = skill.slash
            if trimmed.compare(slash, options: .caseInsensitive) == .orderedSame {
                return (skill, "")
            }
            guard trimmed.count > slash.count else { continue }
            let head = trimmed.prefix(slash.count)
            guard head.compare(slash, options: .caseInsensitive) == .orderedSame else { continue }
            let nextIndex = trimmed.index(trimmed.startIndex, offsetBy: slash.count)
            let next = trimmed[nextIndex]
            guard next == " " || next == "\n" || next == "\t" else { continue }
            let rest = trimmed[trimmed.index(after: nextIndex)...]
                .trimmingCharacters(in: .whitespacesAndNewlines)
            return (skill, rest)
        }
        return (nil, trimmed)
    }
}

struct AskForthPreface: Equatable {
    var text: String
    var clipped: Bool
}

struct AskForthReferenceExcerpt: Equatable {
    var text: String
    var clipped: Bool
}

enum AskForthSession {
    static let liveMarker = "\\ --- live ---"
    static let draftMarker = "\\ --- earlier draft ---"
    static let contextCap = 16_000
    /// Full text kept for the newest prompts. Older prompts become one line.
    static let recentPromptCount = 3
    static let promptLineLimit = 160
    static let promptBodyCap = 4_000
    static let referenceWindowCap = 8_000
    static let instructionCap = 4_000
    static let defaultInstructions = """
    EditForth / 64Forth rules for Ask Forth:
    - Cells are 64-bit.
    - Prefer CREATE / ALLOT for buffers.
    - Do not use ALLOCATE unless the request asks for it.
    - After boot the search order is FORTH FORTH.
    - Put loadable Forth in one ```forth fence and then stop. If the same kernel error comes back, report that error and stop.
    - Never write the reference file. The reply belongs in the Ask Forth session.
    - One job per word. Name it as a verb. Put ( before -- after ) right after the name.
    - When a Stack model block is present, copy the ( before -- after ) from a line marked copy. Copy is only that stack comment, not a pass on control flow. A line marked not inferred stays not inferred.
    - Do not hold a tower of values across a long word. Lasting state is a VARIABLE. Locals are {: name :}. That is the declaration and is complete. Those values are not on the return stack.
    - Every IF and ELSE ends with THEN. A semicolon does not close IF.
    - DO is ( limit start -- ). 5 0 DO counts 0 through 4. 0 n DO runs once. ?DO skips when start and limit are equal.
    - A word calls itself with RECURSE. Its own name is not available until the semicolon.
    - UNLOOP drops the DO limit and index. EXIT then pops the locals frame. UNLOOP EXIT in a word with {: :} is correct.
    - Flag a >R cell that is still on the return stack when a word with {: :} reaches EXIT.
    - Strings are S" ( c-addr u ) or ." text". A bare quote is not a string.
    """

    enum Entry: Equatable {
        case prompt(text: String, reference: String?)
        case note(String)
    }

    struct Document: Equatable {
        var entries: [Entry]
        var archive: String
        var live: String
    }

    // MARK: - Parse

    /// Header is everything before the first line that is only `{`.
    /// Body after the last `\ --- live ---` line is the live section.
    /// A legacy file with no marker treats the whole body as live.
    static func parse(_ text: String) -> Document {
        let lines = splitLines(normalizeNewlines(text))
        var header: [String] = []
        var body: [String] = []
        var sawCloser = false
        for line in lines {
            if !sawCloser && line.trimmingCharacters(in: .whitespaces) == "{" {
                sawCloser = true
                continue
            }
            if sawCloser {
                body.append(line)
            } else {
                header.append(line)
            }
        }
        guard sawCloser else {
            return Document(entries: [], archive: "", live: trimBoundingNewlines(normalizeNewlines(text)))
        }
        let entries = parseEntries(header)
        if let idx = body.lastIndex(where: { isExactMarker($0, liveMarker) }) {
            let before = body[..<idx].joined(separator: "\n")
            let after = body[body.index(after: idx)...].joined(separator: "\n")
            return Document(
                entries: entries,
                archive: trimBoundingNewlines(before),
                live: trimBoundingNewlines(after)
            )
        }
        return Document(
            entries: entries,
            archive: "",
            live: trimBoundingNewlines(body.joined(separator: "\n"))
        )
    }

    // MARK: - Render

    static func renderHeader(
        model: String,
        temperature: String,
        settingLines: [String],
        sessionReference: String?,
        entries: [Entry]
    ) -> String {
        let modelText = model.trimmingCharacters(in: .whitespacesAndNewlines)
        var lines: [String] = [
            "\\\\ Ask Forth",
            "\\ Model: \(sanitizeHeader(modelText.isEmpty ? "(none)" : modelText))",
            "\\ Temperature: \(sanitizeHeader(temperature))",
        ]
        for raw in settingLines {
            let safe = sanitizeHeader(raw.replacingOccurrences(of: "\n", with: " "))
            if safe.isEmpty { continue }
            lines.append("\\ " + safe)
        }
        lines.append("\\ Reference: \(sanitizeHeader(referenceLabel(sessionReference)))")
        lines.append("\\ Earlier drafts are line comments. INCLUDE loads only the newest section.")
        lines.append("\\")

        var promptIndex = 0
        for entry in entries {
            switch entry {
            case .prompt(let text, let reference):
                promptIndex += 1
                lines.append("\\ Prompt \(promptIndex):")
                lines.append("\\ Reference: \(sanitizeHeader(referenceLabel(reference)))")
                let parts = splitLines(normalizeNewlines(text))
                if parts.isEmpty {
                    lines.append("\\")
                } else {
                    for part in parts {
                        lines.append(storedPromptLine(part))
                    }
                }
            case .note(let note):
                lines.append(storedNoteLine(note))
            }
        }
        lines.append("{")
        return lines.joined(separator: "\n") + "\n"
    }

    /// Header plus commented archive plus the live marker. The model streams after this.
    static func renderPrefix(header: String, archive: String) -> String {
        var s = header
        if !s.hasSuffix("\n") { s += "\n" }
        let arch = trimBoundingNewlines(archive)
        if !arch.isEmpty {
            s += "\n"
            s += arch
            s += "\n"
        }
        s += "\n"
        s += liveMarker
        s += "\n"
        return s
    }

    /// Comment out one live section. Already-archived text must not be passed here.
    static func archiveLive(_ live: String) -> String {
        let core = trimBoundingNewlines(live)
        if core.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { return "" }
        var out: [String] = [draftMarker]
        for line in splitLines(core) {
            if line.isEmpty {
                out.append("\\")
            } else {
                out.append("\\ " + line)
            }
        }
        return out.joined(separator: "\n")
    }

    static func combineArchive(existing: String, added: String) -> String {
        let a = trimBoundingNewlines(existing)
        let b = trimBoundingNewlines(added)
        if a.isEmpty { return b }
        if b.isEmpty { return a }
        return a + "\n\n" + b
    }

    // MARK: - Model text

    /// Make a model reply safe to INCLUDE as the live section.
    /// Fenced prose becomes line comments. `\\`, `\S`, and `\\S` cannot start a word.
    /// An unclosed `(` is closed only when `closeParens` is true (final write).
    static func sanitizeLive(_ text: String, closeParens: Bool) -> String {
        let normalized = normalizeNewlines(text)
        var out = ""
        for piece in fencedPieces(normalized) {
            let rendered = piece.isCode ? sanitizeCode(piece.text) : commentProse(piece.text)
            guard !rendered.isEmpty else { continue }
            if !out.isEmpty && !out.hasSuffix("\n") { out += "\n" }
            out += rendered
        }
        if closeParens {
            out = closeUnclosedParenComments(out)
        }
        return wrapColumns(out)
    }

    /// Break long lines near 80 columns. A `\` comment continues with `\`.
    /// A `."` / `S"` / `C"` / `ABORT"` / `S\"` string stays on one line.
    static let wrapColumn = 80

    private static func wrapColumns(_ text: String, width: Int = wrapColumn) -> String {
        splitLines(text).flatMap { wrapOne($0, width: width) }.joined(separator: "\n")
    }

    private static func wrapOne(_ line: String, width: Int) -> [String] {
        if line.count <= width { return [line] }
        let indent = String(line.prefix(while: { $0 == " " || $0 == "\t" }))
        var body = Substring(line.dropFirst(indent.count))
        if body.isEmpty { return [line] }
        var lines: [String] = []
        var commenting = false
        var first = true
        while !body.isEmpty {
            let prefix = first ? indent : (commenting ? indent + "\\ " : indent)
            first = false
            let budget = max(1, width - prefix.count)
            if body.count <= budget {
                lines.append(prefix + String(body))
                break
            }
            guard let cut = wrapCut(in: body, limit: budget, width: width) else {
                lines.append(prefix + String(body))
                break
            }
            let emitted = prefix + String(body[..<cut])
            lines.append(emitted)
            body = body[cut...].drop(while: { $0 == " " || $0 == "\t" })
            if !commenting && hasLineComment(emitted) {
                commenting = true
            }
        }
        return lines
    }

    /// Index of a space where the line may break. Prefers a space at or
    /// before `limit`. Spaces inside a quoted string are not breaks.
    /// A "phrase in quotes" that fits in `width` stays on one line.
    private static func wrapCut(in source: Substring, limit: Int, width: Int) -> String.Index? {
        let glued = shortPlainQuotes(in: source, width: width)
        var index = source.startIndex
        var columns = 0
        var state = 0 // 0 code, 1 line comment, 2 quoted string
        var token = ""
        var lastBefore: String.Index?
        var firstAfter: String.Index?

        func finishToken() {
            if state == 0 {
                if token == "\\" {
                    state = 1
                } else if stringWords.contains(token) {
                    state = 2
                }
            }
            token = ""
        }

        while index < source.endIndex {
            let ch = source[index]
            if state == 2 {
                if ch == "\"" {
                    state = 0
                } else if ch == "\\" {
                    columns += 1
                    let next = source.index(after: index)
                    if next < source.endIndex {
                        columns += 1
                        index = source.index(after: next)
                        continue
                    }
                }
                columns += 1
                index = source.index(after: index)
                continue
            }
            if ch == " " || ch == "\t" {
                let opensString = state == 0 && stringWords.contains(token)
                finishToken()
                columns += 1
                index = source.index(after: index)
                // The space after ." / S" / C" / ABORT" / S\" belongs to the
                // string. Spaces inside the quotes are not breaks.
                if opensString || state == 2 { continue }
                if glued.contains(where: { $0.contains(source.index(before: index)) }) { continue }
                if columns - 1 <= limit {
                    lastBefore = source.index(before: index)
                } else if firstAfter == nil {
                    firstAfter = source.index(before: index)
                }
                continue
            }
            token.append(ch)
            columns += 1
            index = source.index(after: index)
        }
        finishToken()
        if let lastBefore { return lastBefore }
        return firstAfter
    }

    /// `"..."` spans that fit on one line. The quote inside `."` is not an opener.
    private static func shortPlainQuotes(in source: Substring, width: Int) -> [Range<String.Index>] {
        var ranges: [Range<String.Index>] = []
        var index = source.startIndex
        while index < source.endIndex {
            if source[index] == "\"" {
                let previous = index == source.startIndex ? nil : source[source.index(before: index)]
                let opens = previous == nil || previous == " " || previous == "\t"
                if opens {
                    var end = source.index(after: index)
                    while end < source.endIndex && source[end] != "\"" {
                        end = source.index(after: end)
                    }
                    if end < source.endIndex {
                        end = source.index(after: end)
                        if source[index..<end].count <= width {
                            ranges.append(index..<end)
                        }
                        index = end
                        continue
                    }
                }
            }
            index = source.index(after: index)
        }
        return ranges
    }

    /// True when `line` has a whitespace-delimited `\` outside a quoted string.
    private static func hasLineComment(_ line: String) -> Bool {
        var index = line.startIndex
        var state = 0 // 0 code, 1 string
        var token = ""
        func finish() -> Bool {
            if state == 0 && token == "\\" { return true }
            if state == 0 && stringWords.contains(token) { state = 1 }
            token = ""
            return false
        }
        while index < line.endIndex {
            let ch = line[index]
            if state == 1 {
                if ch == "\"" {
                    state = 0
                } else if ch == "\\" {
                    let next = line.index(after: index)
                    if next < line.endIndex {
                        index = line.index(after: next)
                        continue
                    }
                }
                index = line.index(after: index)
                continue
            }
            if ch == " " || ch == "\t" {
                if finish() { return true }
                index = line.index(after: index)
                continue
            }
            token.append(ch)
            index = line.index(after: index)
        }
        return finish()
    }

    /// One headless `--agent` transcript. `cleanFinish` is `DONE (ok)` with an empty data stack.
    struct AgentRun: Equatable {
        var status: String?
        var depth: String?
        var doneOK: Bool
        var errorExcerpt: String

        var cleanFinish: Bool {
            doneOK && status == "0" && depth == "0"
        }

        /// Non-zero status plus the same error text. A clean run has none.
        var failureSignature: String? {
            guard let status, status != "0", !doneOK else { return nil }
            let excerpt = errorExcerpt.lowercased()
            return excerpt.isEmpty ? status : "\(status)|\(excerpt)"
        }
    }

    static func agentRun(from transcript: String) -> AgentRun {
        var status: String?
        var depth: String?
        var search = transcript[...]
        while let range = search.range(of: "status=") {
            let after = search[range.upperBound...]
            let num = after.prefix(while: { $0 == "-" || $0.isNumber })
            if !num.isEmpty {
                status = String(num)
                if let depthRange = after.range(of: "depth=") {
                    let depthAfter = after[depthRange.upperBound...]
                    let depthNum = depthAfter.prefix(while: { $0 == "-" || $0.isNumber })
                    if !depthNum.isEmpty {
                        depth = String(depthNum)
                    }
                }
            }
            search = after
        }
        let doneOK = transcript.contains("[64Forth agent] DONE (ok)")
            && !transcript.contains("[64Forth agent] DONE (failed)")
        let excerpt = sanitizeHeader(oneLine(errorLines(in: transcript).joined(separator: " | "), limit: 180))
        return AgentRun(status: status, depth: depth, doneOK: doneOK, errorExcerpt: excerpt)
    }

    /// Signature stored on a session note. Nil when that note is a clean or unknown run.
    static func failureSignature(fromNote note: String) -> String? {
        let text = note.trimmingCharacters(in: .whitespaces)
        guard let range = text.range(of: "status=") else { return nil }
        let num = text[range.upperBound...].prefix(while: { $0 == "-" || $0.isNumber })
        guard !num.isEmpty, num != "0" else { return nil }
        var excerpt = ""
        if let err = text.range(of: "error=") {
            excerpt = text[err.upperBound...].trimmingCharacters(in: .whitespaces).lowercased()
        }
        return excerpt.isEmpty ? String(num) : "\(num)|\(excerpt)"
    }

    static func agentEnhanceNote(from transcript: String) -> String {
        let run = agentRun(from: transcript)
        if let status = run.status, let depth = run.depth {
            var note = "\\ Agent enhance: status=\(status) depth=\(depth)"
            if status != "0", !run.errorExcerpt.isEmpty {
                note += " error=\(run.errorExcerpt)"
            }
            return note
        }
        if transcript.contains("DONE (failed)") {
            return "\\ Agent enhance: status=failed"
        }
        if transcript.contains("DONE (ok)") {
            return "\\ Agent enhance: status=0"
        }
        return "\\ Agent enhance: status=unknown"
    }

    /// Lines that name a kernel failure. Agent banners and ordinary program output stay out.
    private static func errorLines(in transcript: String) -> [String] {
        var lines: [String] = []
        for raw in transcript.split(separator: "\n", omittingEmptySubsequences: false) {
            let line = raw.trimmingCharacters(in: .whitespaces)
            if line.isEmpty || line.hasPrefix("[64Forth agent]") { continue }
            let folded = line.lowercased()
            let interesting = folded.contains("undefined:")
                || folded.contains("error")
                || folded.contains("throw")
                || folded.contains("abort")
                || folded.contains("memory access")
            if !interesting { continue }
            lines.append(line)
            if lines.count == 4 { break }
        }
        return lines
    }

    /// Earlier prompts and the previous live section, for a follow-up Ask.
    /// The newest prompts stay verbatim. Older prompts become one line.
    /// A long live section keeps its end, which is the Forth just written.
    /// A clipped follow-up also gets a checkpoint of what that cut removed.
    static func modelPreface(entries: [Entry], previousLive: String, archive: String = "") -> AskForthPreface {
        var clipped = false
        var parts: [String] = [
            "This continues an Ask Forth session. Reply with only the new live Forth for the new request. Do not repeat the header, earlier prompts, or earlier drafts. The host comments out the previous live section; your reply is the only Forth INCLUDE loads."
        ]
        var prompts: [(index: Int, text: String, reference: String?)] = []
        for entry in entries {
            guard case .prompt(let text, let reference) = entry else { continue }
            prompts.append((prompts.count + 1, text, reference))
        }
        var omittedBits: [String] = []
        if !prompts.isEmpty {
            let olderCount = max(0, prompts.count - recentPromptCount)
            let older = prompts.prefix(olderCount)
            let recent = prompts.suffix(prompts.count - olderCount)
            if !older.isEmpty {
                clipped = true
                var lines = "Earlier prompts (one line each):\n"
                for item in older {
                    lines += "\(item.index). \(oneLine(item.text, limit: promptLineLimit))\n"
                    let flat = item.text.split(whereSeparator: \.isWhitespace).joined(separator: " ")
                    if flat.count > promptLineLimit {
                        let rest = oneLine(String(flat.dropFirst(promptLineLimit)), limit: 240)
                        if !rest.isEmpty {
                            omittedBits.append("Prompt \(item.index) continued: \(rest)")
                        }
                    }
                }
                parts.append(lines.trimmingCharacters(in: .newlines))
            }
            var promptBlock = ""
            for item in recent {
                if !promptBlock.isEmpty { promptBlock += "\n" }
                promptBlock += "\(item.index). "
                if let reference = item.reference, !reference.isEmpty {
                    promptBlock += "[reference: \(reference)] "
                }
                let body = clipTail(item.text, cap: promptBodyCap, note: "[earlier prompt text omitted — showing the end]\n")
                if body.clipped {
                    clipped = true
                    let headCount = max(0, item.text.count - promptBodyCap)
                    let began = oneLine(String(item.text.prefix(headCount)), limit: 240)
                    if !began.isEmpty {
                        omittedBits.append("Prompt \(item.index) began: \(began)")
                    }
                }
                promptBlock += body.text
            }
            parts.append("Earlier prompts:\n" + promptBlock)
        }
        let live = trimBoundingNewlines(previousLive)
        var droppedLiveHead = ""
        var keptLive = ""
        if !live.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            if live.count > contextCap {
                clipped = true
                droppedLiveHead = String(live.prefix(live.count - contextCap))
                keptLive = String(live.suffix(contextCap))
                parts.append("Previous live Forth:\n[earlier live Forth omitted — showing the end]\n" + keptLive)
            } else {
                keptLive = live
                parts.append("Previous live Forth:\n" + live)
            }
        }
        if clipped {
            let checkpoint = sessionCheckpoint(
                entries: entries,
                omittedBits: omittedBits,
                droppedLiveHead: droppedLiveHead,
                keptLive: keptLive,
                archive: archive
            )
            parts.insert(checkpoint, at: 1)
        }
        return AskForthPreface(text: parts.joined(separator: "\n\n"), clipped: clipped)
    }

    /// Facts from the text a follow-up no longer sends in full.
    private static func sessionCheckpoint(
        entries: [Entry],
        omittedBits: [String],
        droppedLiveHead: String,
        keptLive: String,
        archive: String
    ) -> String {
        var objective = "(none)"
        for entry in entries {
            guard case .prompt(let text, _) = entry else { continue }
            let line = oneLine(text, limit: 400)
            if !line.isEmpty { objective = line }
            break
        }
        let requirements = omittedBits.isEmpty
            ? "(none)"
            : omittedBits.prefix(4).map { "- \($0)" }.joined(separator: "\n")
        let decisions = colonSummaries(in: droppedLiveHead, limit: 8)
        let decisionText = decisions.isEmpty ? "(none)" : decisions.map { "- \($0)" }.joined(separator: "\n")
        let keptNames = Set(colonNames(in: keptLive))
        var completed: [String] = []
        for name in colonNames(in: uncommentArchive(archive)) where !keptNames.contains(name) {
            completed.append(name)
            if completed.count == 8 { break }
        }
        let completedText = completed.isEmpty ? "(none)" : completed.map { "- \($0)" }.joined(separator: "\n")
        var blocked: [String] = []
        var errors: [String] = []
        for entry in entries {
            guard case .note(let note) = entry else { continue }
            guard failureSignature(fromNote: note) != nil else { continue }
            blocked.append(oneLine(note, limit: 200))
            if let err = note.range(of: "error=") {
                let excerpt = note[err.upperBound...].trimmingCharacters(in: .whitespaces)
                if !excerpt.isEmpty { errors.append(String(excerpt)) }
            }
            if blocked.count == 4 { break }
        }
        let blockedText = blocked.isEmpty ? "(none)" : blocked.map { "- \($0)" }.joined(separator: "\n")
        let errorText = errors.isEmpty ? "(none)" : errors.map { "- \($0)" }.joined(separator: "\n")
        return """
        Session checkpoint (earlier context was clipped; keep these facts):
        ## Objective
        - \(objective)
        ## Requirements
        \(requirements)
        ## Decisions
        \(decisionText)
        ## Work State
        ### Completed
        \(completedText)
        ### Blocked
        \(blockedText)
        ## Next Move
        - Answer the new request that follows this preface.
        ## Important Context
        \(errorText)
        """
    }

    private static func uncommentArchive(_ archive: String) -> String {
        splitDrafts(archive).map { uncommentDraft($0) }.joined(separator: "\n")
    }

    private static func colonSummaries(in text: String, limit: Int) -> [String] {
        var found: [String] = []
        for line in splitLines(text) {
            let code = codeBody(line)
            guard code.hasPrefix(": ") else { continue }
            let summary = code.count > 120 ? String(code.prefix(120)) + "…" : code
            found.append(summary)
            if found.count == limit { break }
        }
        return found
    }

    private static func colonNames(in text: String) -> [String] {
        var names: [String] = []
        for line in splitLines(text) {
            let code = codeBody(line)
            guard code.hasPrefix(": ") else { continue }
            let name = code.dropFirst(2).prefix(while: { !$0.isWhitespace })
            if name.isEmpty { continue }
            let word = String(name)
            if word == "NONAME" || names.contains(word) { continue }
            names.append(word)
        }
        return names
    }

    private static func codeBody(_ line: String) -> String {
        var code = line.trimmingCharacters(in: .whitespaces)
        if code == "\\" { return "" }
        if code.hasPrefix("\\ ") {
            code = String(code.dropFirst(2)).trimmingCharacters(in: .whitespaces)
        }
        return code
    }

    /// Caret window from the reference file. The whole file is not sent.
    /// `clipped` is true only when that window itself was cut.
    /// `fileText == nil` means the buffer could not be read.
    static func referenceExcerpt(
        path: String,
        fileText: String?,
        window: String,
        startLine: Int,
        endLine: Int,
        lineCount: Int
    ) -> AskForthReferenceExcerpt {
        guard let fileText else {
            return AskForthReferenceExcerpt(
                text: "Read-only reference file could not be read: \(path)\nContinue without its contents.",
                clipped: false
            )
        }
        let intro = """
        Read-only reference file (never write this file; put suggestions only in the Ask Forth reply):
        Path: \(path)
        """
        if fileText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return AskForthReferenceExcerpt(text: intro + "\nThe file is empty.", clipped: false)
        }
        let shown = clipHead(window, cap: referenceWindowCap, note: "\n[truncated — caret excerpt continues]")
        let span = lineCount > 0 ? "Lines \(startLine)–\(endLine) of \(lineCount), around the caret:" : "Around the caret:"
        return AskForthReferenceExcerpt(
            text: intro + "\n" + span + "\n" + shown.text,
            clipped: shown.clipped
        )
    }

    /// Keep the start of a user instruction file. Rules are written at the top.
    static func cappedInstructions(_ text: String) -> (text: String, clipped: Bool) {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty { return ("", false) }
        let shown = clipHead(trimmed, cap: instructionCap, note: "\n[truncated — instructions continue]")
        return (shown.text, shown.clipped)
    }

    static func hasEarlierDraft(_ text: String) -> Bool {
        parse(text).archive.contains(draftMarker)
    }

    /// Swap the last archived draft into the live section.
    /// The current live section becomes the new last draft.
    static func promotePreviousDraft(archive: String, live: String) -> (archive: String, live: String)? {
        let blocks = splitDrafts(archive)
        guard let last = blocks.last else { return nil }
        let restored = uncommentDraft(last)
        let earlier = blocks.dropLast().map { trimBoundingNewlines($0) }.filter { !$0.isEmpty }
        let prior = earlier.joined(separator: "\n\n")
        let newArchive = combineArchive(existing: prior, added: archiveLive(live))
        return (newArchive, restored)
    }

    /// Rewrite the body after the `{` closer. The header stays as it is.
    static func replacingBody(in text: String, archive: String, live: String) -> String {
        let lines = splitLines(normalizeNewlines(text))
        var header: [String] = []
        var sawCloser = false
        for line in lines {
            header.append(line)
            if line.trimmingCharacters(in: .whitespaces) == "{" {
                sawCloser = true
                break
            }
        }
        let liveBody = trimBoundingNewlines(live)
        let body = liveBody.isEmpty ? "" : liveBody + "\n"
        guard sawCloser else {
            return renderPrefix(header: "", archive: archive) + body
        }
        let headerText = header.joined(separator: "\n") + "\n"
        return renderPrefix(header: headerText, archive: archive) + body
    }

    /// Replace the header through the `{` closer. The archive and live section stay.
    static func replacingHeader(in text: String, header: String) -> String {
        let lines = splitLines(normalizeNewlines(text))
        guard let index = lines.firstIndex(where: { $0.trimmingCharacters(in: .whitespaces) == "{" }) else {
            return header.hasSuffix("\n") ? header : header + "\n"
        }
        let body = lines[lines.index(after: index)...].joined(separator: "\n")
        var headerText = normalizeNewlines(header)
        if !headerText.hasSuffix("\n") { headerText += "\n" }
        if body.isEmpty { return headerText }
        return headerText + body
    }

    /// Case-insensitive line search. Hits include a few neighboring lines.
    static func searchReference(query: String, path: String, contents: String, maxHits: Int = 8, contextLines: Int = 2) -> String {
        let needle = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !needle.isEmpty else { return "Error: missing query" }
        let lines = splitLines(normalizeNewlines(contents))
        let folded = needle.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: .current)
        var hits: [Int] = []
        for (index, line) in lines.enumerated() {
            let hay = line.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: .current)
            if hay.contains(folded) {
                hits.append(index)
                if hits.count == maxHits { break }
            }
        }
        if hits.isEmpty {
            return "Reference: no hits for “\(needle)” in \(path)."
        }
        var blocks: [String] = []
        blocks.append("Reference search \(path) — \(hits.count) hit(s) for “\(needle)”:")
        var covered = Set<Int>()
        for hit in hits {
            let start = max(0, hit - contextLines)
            let end = min(lines.count - 1, hit + contextLines)
            var chunk = ""
            for index in start...end where !covered.contains(index) {
                covered.insert(index)
                let raw = lines[index]
                let shown = raw.count > 200 ? String(raw.prefix(200)) + "…" : raw
                let mark = index == hit ? ">" : " "
                chunk += String(format: "%@%5d| %@\n", mark, index + 1, shown)
            }
            if !chunk.isEmpty { blocks.append(chunk.trimmingCharacters(in: .newlines)) }
        }
        if hits.count == maxHits {
            blocks.append("Stopped after \(maxHits) hits.")
        }
        return blocks.joined(separator: "\n\n")
    }

    static func sessionMenuLabel(text: String, filename: String) -> String {
        let doc = parse(text)
        for entry in doc.entries {
            guard case .prompt(let prompt, _) = entry else { continue }
            let line = oneLine(prompt, limit: 72)
            if line.isEmpty { continue }
            return "\(filename) — \(line)"
        }
        return filename
    }

    static func oneLine(_ text: String, limit: Int) -> String {
        let flat = text
            .split(whereSeparator: \.isWhitespace)
            .joined(separator: " ")
        if flat.count <= limit { return flat }
        return String(flat.prefix(limit)) + "…"
    }

    private static func clipTail(_ text: String, cap: Int, note: String) -> (text: String, clipped: Bool) {
        if text.count <= cap { return (text, false) }
        return (note + String(text.suffix(cap)), true)
    }

    static func clipHead(_ text: String, cap: Int, note: String) -> (text: String, clipped: Bool) {
        if text.count <= cap { return (text, false) }
        return (String(text.prefix(cap)) + note, true)
    }

    private static func splitDrafts(_ archive: String) -> [String] {
        let lines = splitLines(normalizeNewlines(trimBoundingNewlines(archive)))
        var blocks: [[String]] = []
        var current: [String] = []
        var saw = false
        for line in lines {
            if isExactMarker(line, draftMarker) {
                if saw && !current.isEmpty {
                    blocks.append(current)
                }
                current = [line]
                saw = true
            } else if saw {
                current.append(line)
            }
        }
        if saw && !current.isEmpty { blocks.append(current) }
        return blocks.map { $0.joined(separator: "\n") }
    }

    private static func uncommentDraft(_ block: String) -> String {
        var lines = splitLines(normalizeNewlines(block))
        if let first = lines.first, isExactMarker(first, draftMarker) {
            lines.removeFirst()
        }
        let body = lines.map { line -> String in
            if line == "\\" { return "" }
            if line.hasPrefix("\\ ") { return String(line.dropFirst(2)) }
            return line
        }
        return trimBoundingNewlines(body.joined(separator: "\n"))
    }

    // MARK: - Header safety

    /// `{` ends an F-PC `\\` block comment. The header must not contain one before the closer.
    static func sanitizeHeader(_ text: String) -> String {
        normalizeNewlines(text).replacingOccurrences(of: "{", with: "(brace)")
    }

    // MARK: - Private

    private static func referenceLabel(_ path: String?) -> String {
        let trimmed = path?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return trimmed.isEmpty ? "(none)" : trimmed
    }

    private static func parseEntries(_ header: [String]) -> [Entry] {
        var entries: [Entry] = []
        var i = 0
        while i < header.count {
            let line = header[i]
            if isPromptStart(line) {
                i += 1
                var reference: String?
                if i < header.count, header[i].hasPrefix("\\ Reference:") {
                    reference = parseReferenceLine(header[i])
                    i += 1
                }
                var textLines: [String] = []
                while i < header.count {
                    let current = header[i]
                    if isPromptStart(current) || isAgentNote(current) { break }
                    if let body = promptBodyLine(current) {
                        textLines.append(body)
                    }
                    i += 1
                }
                entries.append(.prompt(text: textLines.joined(separator: "\n"), reference: reference))
            } else if isAgentNote(line) {
                entries.append(.note(storedNoteLine(line)))
                i += 1
            } else {
                i += 1
            }
        }
        return entries
    }

    private static func parseReferenceLine(_ line: String) -> String? {
        let prefix = "\\ Reference:"
        guard line.hasPrefix(prefix) else { return nil }
        let value = line.dropFirst(prefix.count).trimmingCharacters(in: .whitespaces)
        if value.isEmpty || value == "(none)" { return nil }
        return String(value)
    }

    private static func promptBodyLine(_ line: String) -> String? {
        if line == "\\" { return "" }
        if line.hasPrefix("\\ ") { return String(line.dropFirst(2)) }
        return nil
    }

    private static func isPromptStart(_ line: String) -> Bool {
        let trimmed = line.trimmingCharacters(in: .whitespaces)
        let prefix = "\\ Prompt"
        guard trimmed.hasPrefix(prefix) else { return false }
        let rest = trimmed.dropFirst(prefix.count)
        if rest == ":" { return true }
        guard rest.first == " " else { return false }
        let after = rest.dropFirst()
        guard after.last == ":" else { return false }
        let number = after.dropLast()
        return !number.isEmpty && number.allSatisfy(\.isNumber)
    }

    private static func isAgentNote(_ line: String) -> Bool {
        line.trimmingCharacters(in: .whitespaces).hasPrefix("\\ Agent enhance:")
    }

    private static func storedPromptLine(_ rawLine: String) -> String {
        let safe = sanitizeHeader(rawLine).replacingOccurrences(of: "\n", with: " ")
        if safe.isEmpty { return "\\" }
        let line = "\\ " + safe
        if isPromptStart(line) || isAgentNote(line) {
            return "\\  " + safe
        }
        return line
    }

    private static func storedNoteLine(_ note: String) -> String {
        var line = note.trimmingCharacters(in: .whitespaces)
        if line.isEmpty { return "\\ Agent enhance: status=unknown" }
        if !line.hasPrefix("\\") {
            line = "\\ " + line
        }
        return sanitizeHeader(line)
    }

    private struct Piece {
        var isCode: Bool
        var text: String
    }

    private static func fencedPieces(_ text: String) -> [Piece] {
        let fence = "```"
        guard text.contains(fence) else { return [Piece(isCode: true, text: text)] }
        let parts = text.components(separatedBy: fence)
        var pieces: [Piece] = []
        for (idx, part) in parts.enumerated() {
            if idx % 2 == 0 {
                pieces.append(Piece(isCode: false, text: part))
            } else {
                var code = part
                if let newline = code.firstIndex(of: "\n") {
                    code = String(code[code.index(after: newline)...])
                } else {
                    code = ""
                }
                pieces.append(Piece(isCode: true, text: code))
            }
        }
        return pieces
    }

    private static func commentProse(_ prose: String) -> String {
        var s = prose
        if s.hasPrefix("\n") { s.removeFirst() }
        if s.hasSuffix("\n") { s.removeLast() }
        if s.isEmpty { return "" }
        return splitLines(s).map { line in
            if line.isEmpty { return "\\" }
            if line == "\\" || line.hasPrefix("\\ ") { return neutralizeMarker(line) }
            return neutralizeMarker("\\ " + line)
        }.joined(separator: "\n")
    }

    private static func sanitizeCode(_ code: String) -> String {
        if code.isEmpty { return "" }
        return splitLines(code).map { neutralizeCodeLine($0) }.joined(separator: "\n")
    }

    private static func neutralizeCodeLine(_ line: String) -> String {
        if line.isEmpty { return line }
        if isExactMarker(line, liveMarker) || isExactMarker(line, draftMarker) || firstTokenForbidden(line) {
            return "\\ " + line
        }
        return line
    }

    private static func neutralizeMarker(_ line: String) -> String {
        if isExactMarker(line, liveMarker) || isExactMarker(line, draftMarker) {
            return "\\ " + line
        }
        return line
    }

    private static func firstTokenForbidden(_ line: String) -> Bool {
        let trimmed = line.drop(while: { $0 == " " || $0 == "\t" })
        if trimmed.isEmpty { return false }
        let token = trimmed.prefix(while: { !$0.isWhitespace })
        return token == "\\\\" || token == "\\\\S" || token == "\\S"
    }

    private static func isExactMarker(_ line: String, _ marker: String) -> Bool {
        line.trimmingCharacters(in: .whitespaces) == marker
    }

    private static let stringWords: Set<String> = [".\"", "S\"", "C\"", "ABORT\"", "S\\\""]

    /// True when a whitespace-delimited `(` or `.(` is still open.
    /// Line comments and `."` / `S"` / `C"` / `ABORT"` / `S\"` strings do not count.
    private static func parenCommentIsOpen(_ text: String) -> Bool {
        var index = text.startIndex
        var state = 0 // 0 code, 1 line comment, 2 paren, 3 string
        while index < text.endIndex {
            let ch = text[index]
            if state == 1 {
                if ch == "\n" { state = 0 }
                index = text.index(after: index)
                continue
            }
            if state == 2 {
                if ch == ")" { state = 0 }
                index = text.index(after: index)
                continue
            }
            if state == 3 {
                if ch == "\"" {
                    state = 0
                } else if ch == "\\" {
                    let next = text.index(after: index)
                    if next < text.endIndex {
                        index = text.index(after: next)
                        continue
                    }
                }
                index = text.index(after: index)
                continue
            }
            if ch == " " || ch == "\t" || ch == "\n" || ch == "\r" {
                index = text.index(after: index)
                continue
            }
            let start = index
            while index < text.endIndex {
                let c = text[index]
                if c == " " || c == "\t" || c == "\n" || c == "\r" { break }
                index = text.index(after: index)
            }
            let token = String(text[start..<index])
            if token == "\\" {
                state = 1
            } else if token == "(" || token == ".(" {
                state = 2
            } else if stringWords.contains(token) {
                state = 3
            }
        }
        return state == 2
    }

    private static func closeUnclosedParenComments(_ text: String) -> String {
        guard parenCommentIsOpen(text) else { return text }
        if text.isEmpty { return ")" }
        if text.last?.isWhitespace == true { return text + ")" }
        return text + " )"
    }

    /// Drop a second copy of the same block (about a paragraph, at least
    /// `minimum` characters). Adjacent copies, a later copy after other text,
    /// a later paragraph that reuses an 80-character run, a second
    /// `path:line` review heading, and an 80-character run that repeats
    /// inside one paragraph (including wrapped lines) all count. A still-growing
    /// prefix of a copy is left alone. Short repeats such as `DUP DUP` stay.
    /// The kept text ends at the first copy.
    static func cuttingRepeatedBlock(_ text: String, minimum: Int = 80) -> (text: String, didCut: Bool) {
        guard minimum > 0, text.count >= minimum * 2 else { return (text, false) }
        var current = normalizeNewlines(text)
        var didCut = false
        for _ in 0..<6 {
            guard let offset = adjacentRepeatOffset(in: current, minimum: minimum),
                  offset > 0,
                  let end = current.index(current.startIndex, offsetBy: offset, limitedBy: current.endIndex),
                  end < current.endIndex else { break }
            let kept = trimTrailingWhitespace(String(current[..<end]))
            if kept.isEmpty || kept.count >= trimTrailingWhitespace(current).count { break }
            current = kept
            didCut = true
        }
        guard didCut else { return (text, false) }
        return (current, true)
    }

    /// Repeat cut for every skill. Review also drops a replacement program
    /// that follows the notes (a markdown fence or a colon definition with a
    /// Forth body). Word and Port keep that Forth.
    static func applyingHostCuts(
        _ text: String,
        skill: AskForthSkill?
    ) -> (text: String, repetition: Bool, rewrite: Bool) {
        let repeatCut = cuttingRepeatedBlock(text)
        var current = repeatCut.didCut ? repeatCut.text : text
        var rewrite = false
        if skill == .review {
            let rw = cuttingReviewRewrite(current)
            if rw.didCut {
                current = rw.text
                rewrite = true
            }
        }
        return (current, repeatCut.didCut, rewrite)
    }

    /// Drop a replacement program after the notes. A ``` fence or a colon
    /// definition with a Forth body is a replacement. Stack-model citation
    /// lines (`— copy`, `not inferred`) stay. A reply that is only Forth is
    /// left alone; cutting would leave the live section empty. Call only
    /// for Review.
    static func cuttingReviewRewrite(_ text: String) -> (text: String, didCut: Bool) {
        let current = normalizeNewlines(text)
        guard let offset = reviewRewriteOffset(in: current) else { return (text, false) }
        guard offset >= 0, offset <= current.count else { return (text, false) }
        let end = current.index(current.startIndex, offsetBy: offset)
        let kept = trimTrailingWhitespace(String(current[..<end]))
        if kept.isEmpty { return (text, false) }
        if kept.count >= trimTrailingWhitespace(current).count { return (text, false) }
        return (kept, true)
    }

    private static func reviewRewriteOffset(in text: String) -> Int? {
        let lines = indexedLines(text)
        var i = 0
        while i < lines.count {
            let line = lines[i]
            if isMarkdownFence(line.text) {
                return line.offset
            }
            if isColonDefinitionLine(line.text) {
                if colonLineHasSameLineBody(line.text) {
                    return line.offset
                }
                if let next = nextNonemptyLine(lines, after: i), isIndentedForthBody(next.text) {
                    // Keep a stack-model citation; the replacement starts at the body.
                    return isStackModelCitation(line.text) ? next.offset : line.offset
                }
            }
            i += 1
        }
        return nil
    }

    private static func nextNonemptyLine(_ lines: [IndexedLine], after index: Int) -> IndexedLine? {
        var i = index + 1
        while i < lines.count {
            if !lines[i].text.trimmingCharacters(in: .whitespaces).isEmpty {
                return lines[i]
            }
            i += 1
        }
        return nil
    }

    private static func isMarkdownFence(_ line: String) -> Bool {
        let t = line.trimmingCharacters(in: .whitespaces)
        guard t.hasPrefix("```") else { return false }
        let tag = t.dropFirst(3).trimmingCharacters(in: .whitespaces).lowercased()
        return tag.isEmpty || tag.allSatisfy { $0.isLetter || $0.isNumber || $0 == "-" || $0 == "_" }
    }

    private static func isColonDefinitionLine(_ line: String) -> Bool {
        colonDefinitionName(line) != nil
    }

    private static func colonDefinitionName(_ line: String) -> String? {
        let t = line.trimmingCharacters(in: .whitespaces)
        guard t.hasPrefix(": ") else { return nil }
        let rest = t.dropFirst(2).trimmingCharacters(in: .whitespaces)
        guard let name = rest.split(whereSeparator: \.isWhitespace).first, !name.isEmpty else {
            return nil
        }
        return String(name)
    }

    private static func isStackModelCitation(_ line: String) -> Bool {
        let t = line.trimmingCharacters(in: .whitespaces)
        guard isColonDefinitionLine(t) else { return false }
        if t.contains("\u{2014}") || t.contains("\u{2013}") { return true }
        let lower = t.lowercased()
        if lower.contains("not inferred") { return true }
        if lower.contains(" copy;") || lower.contains(" copy:") { return true }
        if lower.hasSuffix(" copy") { return true }
        if lower.contains(" traced (") || lower.contains(" traced(") { return true }
        return false
    }

    private static func colonLineHasSameLineBody(_ line: String) -> Bool {
        if isStackModelCitation(line) { return false }
        guard let name = colonDefinitionName(line) else { return false }
        var rest = line.trimmingCharacters(in: .whitespaces)
        rest = String(rest.dropFirst(2).trimmingCharacters(in: .whitespaces))
        if rest.hasPrefix(name) {
            rest = String(rest.dropFirst(name.count))
        }
        rest = rest.trimmingCharacters(in: .whitespaces)
        if rest.hasPrefix("("), let close = rest.firstIndex(of: ")") {
            rest = String(rest[rest.index(after: close)...]).trimmingCharacters(in: .whitespaces)
        }
        if rest.isEmpty { return false }
        if isStackModelCitation(": x " + rest) { return false }
        return isForthCode(rest)
    }

    /// Indented line whose tokens are Forth, not an English note.
    private static func isIndentedForthBody(_ line: String) -> Bool {
        guard let first = line.first, first == " " || first == "\t" else { return false }
        let t = line.trimmingCharacters(in: .whitespaces)
        guard !t.isEmpty else { return false }
        if t.hasPrefix("\\") || t.hasPrefix(";") || t.hasPrefix("#") { return false }
        if t.hasPrefix("**") || t.hasPrefix("- ") || t.hasPrefix("* ") { return false }
        if isMarkdownFence(t) || isColonDefinitionLine(t) { return false }
        if citationHeadingKey(t) != nil { return false }
        return isForthCode(t)
    }

    private static let forthKeywords: Set<String> = [
        "if", "then", "else", "do", "?do", "loop", "+loop",
        "begin", "until", "while", "repeat", "again",
        "exit", "unloop", "leave", "recurse",
        "dup", "drop", "swap", "over", "rot", "nip", "tuck", "pick", "roll",
        "2dup", "2drop", "2swap",
        "and", "or", "xor", "invert", "mod", "abs", "min", "max", "negate",
        "lshift", "rshift",
        "create", "allot", "variable", "constant", "value", "to", "immediate",
        "does>", "include", "require",
        "emit", "cr", "space", "spaces", "type", "key", "accept",
        "i", "j",
        "here", "align", "aligned", "cells", "cell+", "chars", "char+",
        "s\"", ".\"",
        "true", "false",
    ]

    /// Tokens that look like Forth, not English. A `\\` comment is stripped.
    private static func isForthCode(_ text: String) -> Bool {
        var s = text.trimmingCharacters(in: .whitespaces)
        if s.isEmpty { return false }
        if s.hasPrefix("\\") { return false }
        if let r = s.range(of: " \\") {
            s = String(s[..<r.lowerBound]).trimmingCharacters(in: .whitespaces)
        }
        if s.isEmpty { return false }
        let tokens = s.split(whereSeparator: \.isWhitespace).map(String.init)
        guard !tokens.isEmpty else { return false }
        return tokens.allSatisfy(isForthToken)
    }

    private static func isForthToken(_ raw: String) -> Bool {
        let tok = raw
        if tok.isEmpty { return true }
        let lower = tok.lowercased()
        if forthKeywords.contains(lower) { return true }
        if Int(tok) != nil { return true }
        if tok.hasPrefix("$"), tok.count > 1 { return true }
        if tok.hasPrefix("(") { return true }
        if tok == ")" || tok == ";" || tok == ":" { return true }
        if tok == "{:" || tok == ":}" { return true }
        let symbols = CharacterSet(charactersIn: "+-*/=<>@!?.:;,[]{}#'`\"\\")
        if tok.unicodeScalars.allSatisfy({ symbols.contains($0) }) { return true }
        if tok.contains(where: \.isNumber),
           tok.allSatisfy({ $0.isNumber || "+-*=<>./".contains($0) }) {
            return true
        }
        if tok.count <= 4 { return true }
        let letters = tok.filter(\.isLetter)
        if !letters.isEmpty && letters.allSatisfy({ $0.isUppercase }) { return true }
        return false
    }

    private struct IndexedLine {
        var offset: Int
        var text: String
        var collapsed: String
    }

    private static func adjacentRepeatOffset(in text: String, minimum: Int) -> Int? {
        let lines = indexedLines(text)
        var best: Int?
        func consider(_ offset: Int?) {
            guard let offset, offset >= minimum else { return }
            if best == nil || offset < best! { best = offset }
        }
        consider(paragraphRepeatOffset(lines: lines, minimum: minimum))
        consider(sharedParagraphRunOffset(lines: lines, minimum: minimum))
        consider(inParagraphRepeatOffset(in: text, lines: lines, minimum: minimum))
        if let heading = citationHeadingRepeatOffset(lines: lines), heading > 0 {
            if best == nil || heading < best! { best = heading }
        }
        consider(lineBlockRepeatOffset(lines: lines, minimum: minimum))
        for line in lines where line.text.count >= minimum * 2 {
            consider(sameLineRepeatOffset(line, minimum: minimum))
        }
        return best
    }

    /// Blank-line paragraphs. Comparison collapses whitespace, so a wrapped
    /// copy still matches the first one. A later copy after other text counts.
    private static func paragraphRepeatOffset(lines: [IndexedLine], minimum: Int) -> Int? {
        let paras = paragraphs(from: lines)
        guard paras.count >= 2 else { return nil }
        for j in 1..<paras.count {
            for i in 0..<j {
                if paras[i].collapsed.count >= minimum && paras[i].collapsed == paras[j].collapsed {
                    return paras[j].offset
                }
            }
        }
        return nil
    }

    /// A later paragraph that reuses an 80-character run from an earlier one.
    private static func sharedParagraphRunOffset(lines: [IndexedLine], minimum: Int) -> Int? {
        let paras = paragraphs(from: lines)
        guard paras.count >= 2 else { return nil }
        for j in 1..<paras.count {
            for i in 0..<j {
                if hasSharedRun(paras[i].collapsed, paras[j].collapsed, minimum: minimum) {
                    return paras[j].offset
                }
            }
        }
        return nil
    }

    private struct Para {
        var offset: Int
        var collapsed: String
    }

    private static func paragraphs(from lines: [IndexedLine]) -> [Para] {
        var paras: [Para] = []
        var start: Int?
        var parts: [String] = []
        func flush() {
            defer {
                start = nil
                parts = []
            }
            guard let start else { return }
            let collapsed = collapseWhitespace(parts.joined(separator: " "))
            if !collapsed.isEmpty {
                paras.append(Para(offset: start, collapsed: collapsed))
            }
        }
        for line in lines {
            if line.collapsed.isEmpty {
                flush()
            } else {
                if start == nil { start = line.offset }
                parts.append(line.text)
            }
        }
        flush()
        return paras
    }

    private static func hasSharedRun(_ a: String, _ b: String, minimum: Int) -> Bool {
        guard a.count >= minimum, b.count >= minimum, a != b else { return false }
        let (short, long) = a.count <= b.count ? (a, b) : (b, a)
        // A still-growing copy is a prefix of the first paragraph. Leave it.
        if long.hasPrefix(short) { return false }
        if long.contains(short) { return true }
        var index = short.startIndex
        var windows = 0
        while short.distance(from: index, to: short.endIndex) >= minimum {
            let end = short.index(index, offsetBy: minimum)
            if long.contains(short[index..<end]) { return true }
            windows += 1
            if windows >= 400 { return false }
            index = short.index(after: index)
        }
        return false
    }

    /// An 80-character run that repeats inside one paragraph after wrapping.
    /// Comparison collapses whitespace so a wrapped copy still matches.
    /// The cut is the original offset of the second copy.
    private static func inParagraphRepeatOffset(in text: String, lines: [IndexedLine], minimum: Int) -> Int? {
        var best: Int?
        var startIdx: Int?
        var lastIdx: Int?
        func flush() {
            defer {
                startIdx = nil
                lastIdx = nil
            }
            guard let startIdx, let lastIdx else { return }
            let start = lines[startIdx].offset
            let end = lines[lastIdx].offset + lines[lastIdx].text.count
            guard end - start >= minimum * 2 else { return }
            guard let s = text.index(text.startIndex, offsetBy: start, limitedBy: text.endIndex),
                  let e = text.index(text.startIndex, offsetBy: end, limitedBy: text.endIndex) else { return }
            let mapped = collapseMapping(String(text[s..<e]), base: start)
            guard mapped.chars.count >= minimum * 2 else { return }
            if let cut = firstRepeatedWindow(mapped.chars, origins: mapped.origins, minimum: minimum) {
                if best == nil || cut < best! { best = cut }
            }
        }
        for (idx, line) in lines.enumerated() {
            if line.collapsed.isEmpty {
                flush()
            } else {
                if startIdx == nil { startIdx = idx }
                lastIdx = idx
            }
        }
        flush()
        return best
    }

    private struct CollapsedMap {
        var chars: [Character]
        var origins: [Int]
    }

    private static func collapseMapping(_ text: String, base: Int) -> CollapsedMap {
        var chars: [Character] = []
        var origins: [Int] = []
        var pendingSpace = false
        var pendingOrigin = 0
        var offset = base
        for char in text {
            if char.isWhitespace {
                if !pendingSpace {
                    pendingSpace = true
                    pendingOrigin = offset
                }
            } else {
                if pendingSpace && !chars.isEmpty {
                    chars.append(" ")
                    origins.append(pendingOrigin)
                }
                pendingSpace = false
                chars.append(char)
                origins.append(offset)
            }
            offset += 1
        }
        return CollapsedMap(chars: chars, origins: origins)
    }

    /// Earliest non-overlapping 80-character window that appears twice.
    /// A still-growing second copy is left until it reaches `minimum`.
    private static func firstRepeatedWindow(_ chars: [Character], origins: [Int], minimum: Int) -> Int? {
        let n = chars.count
        guard n >= minimum * 2, origins.count == n else { return nil }
        let codes = chars.map { Int($0.unicodeScalars.first?.value ?? 0) }
        let hashBase = 257
        var power = 1
        for _ in 1..<minimum {
            power = power &* hashBase
        }
        var hash = 0
        for i in 0..<minimum {
            hash = hash &* hashBase &+ codes[i]
        }
        var seen: [Int: Int] = [hash: 0]
        var i = 1
        let limit = n - minimum
        while i <= limit {
            hash = (hash &- codes[i - 1] &* power) &* hashBase &+ codes[i + minimum - 1]
            if let first = seen[hash], i >= first + minimum, windowsEqual(chars, first, i, minimum) {
                return origins[i]
            }
            if seen[hash] == nil {
                seen[hash] = i
            }
            i += 1
            if i > 50_000 { break }
        }
        return nil
    }

    private static func windowsEqual(_ chars: [Character], _ a: Int, _ b: Int, _ length: Int) -> Bool {
        for k in 0..<length where chars[a + k] != chars[b + k] {
            return false
        }
        return true
    }

    /// A second `path:line` heading for the same site (`\ `, `; / `, or bare).
    private static func citationHeadingRepeatOffset(lines: [IndexedLine]) -> Int? {
        var seen: Set<String> = []
        for line in lines {
            guard let key = citationHeadingKey(line.text) else { continue }
            if seen.contains(key) { return line.offset }
            seen.insert(key)
        }
        return nil
    }

    private static func citationHeadingKey(_ line: String) -> String? {
        let trimmed = line.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty else { return nil }
        var rest = trimmed
        if rest.hasPrefix("; /") {
            rest.removeFirst(3)
        } else if rest.hasPrefix("\\") {
            rest.removeFirst()
        }
        rest = rest.trimmingCharacters(in: .whitespaces)
        return pathLineKey(rest)
    }

    /// `demo-review.fth:21` with or without a `\ ` / `; / ` prefix.
    private static func pathLineKey(_ rest: String) -> String? {
        guard let colon = rest.lastIndex(of: ":") else { return nil }
        let path = rest[..<colon]
        let number = rest[rest.index(after: colon)...]
        guard !path.isEmpty, !path.contains(" "), path.contains("."),
              !number.isEmpty, number.allSatisfy(\.isNumber) else {
            return nil
        }
        return String(path) + ":" + String(number)
    }

    /// Adjacent line groups with no blank line between the copies.
    /// The largest group at the earliest boundary wins, so one long line of a
    /// bigger repeated block is not treated as the whole copy.
    private static func lineBlockRepeatOffset(lines: [IndexedLine], minimum: Int) -> Int? {
        let n = lines.count
        guard n >= 2 else { return nil }
        for boundary in 1..<n {
            let maxBlock = min(boundary, n - boundary)
            var size = maxBlock
            while size >= 1 {
                var matches = true
                var count = 0
                for k in 0..<size {
                    let left = lines[boundary - size + k].collapsed
                    if left != lines[boundary + k].collapsed {
                        matches = false
                        break
                    }
                    count += left.count
                }
                if matches && count >= minimum {
                    return lines[boundary].offset
                }
                size -= 1
            }
        }
        return nil
    }

    private static func sameLineRepeatOffset(_ line: IndexedLine, minimum: Int) -> Int? {
        let chars = Array(line.text)
        guard let local = shiftRepeat(chars, minimum: minimum) else { return nil }
        return line.offset + local
    }

    /// Back-to-back copy, or the same text with only whitespace between the copies.
    private static func shiftRepeat(_ chars: [Character], minimum: Int) -> Int? {
        let n = chars.count
        guard n >= minimum * 2 else { return nil }
        if n.isMultiple(of: 2) {
            let half = n / 2
            if half >= minimum && chars[0..<half] == chars[half..<n] {
                return half
            }
        }
        var index = 0
        while index < n {
            guard chars[index].isWhitespace else {
                index += 1
                continue
            }
            let gap = index
            var end = index
            while end < n && chars[end].isWhitespace { end += 1 }
            let side = gap
            if side == n - end && side >= minimum && chars[0..<gap] == chars[end..<n] {
                return gap
            }
            index = end
        }
        return shiftScan(chars, minimum: minimum)
    }

    private static func shiftScan(_ chars: [Character], minimum: Int) -> Int? {
        let n = chars.count
        let maxShift = min(n - minimum, 2_000)
        guard maxShift >= minimum else { return nil }
        var best: Int?
        var comparisons = 0
        var shift = minimum
        while shift <= maxShift {
            var run = 0
            var index = 0
            let limit = n - shift
            while index < limit {
                comparisons += 1
                if comparisons > 250_000 { return best }
                if chars[index] == chars[index + shift] {
                    run += 1
                    if run >= minimum {
                        let matchStart = index - run + 1
                        let gapStart = matchStart + run
                        let secondStart = matchStart + shift
                        if gapStart <= secondStart && whitespaceOnly(chars, from: gapStart, to: secondStart) {
                            if best == nil || gapStart < best! { best = gapStart }
                            break
                        }
                    }
                } else {
                    run = 0
                }
                index += 1
            }
            if let best, best <= minimum { return best }
            shift += 1
        }
        return best
    }

    private static func whitespaceOnly(_ chars: [Character], from: Int, to: Int) -> Bool {
        guard from >= 0, to <= chars.count, from <= to else { return false }
        if from == to { return true }
        for index in from..<to where !chars[index].isWhitespace {
            return false
        }
        return true
    }

    private static func indexedLines(_ text: String) -> [IndexedLine] {
        var lines: [IndexedLine] = []
        var offset = 0
        var lineStart = 0
        var buffer = ""
        for char in text {
            if char == "\n" {
                lines.append(IndexedLine(offset: lineStart, text: buffer, collapsed: collapseWhitespace(buffer)))
                offset += 1
                lineStart = offset
                buffer = ""
            } else {
                buffer.append(char)
                offset += 1
            }
        }
        if !text.isEmpty {
            lines.append(IndexedLine(offset: lineStart, text: buffer, collapsed: collapseWhitespace(buffer)))
        }
        return lines
    }

    private static func collapseWhitespace(_ text: String) -> String {
        var out = ""
        var pendingSpace = false
        for char in text {
            if char.isWhitespace {
                pendingSpace = true
            } else {
                if pendingSpace && !out.isEmpty { out.append(" ") }
                pendingSpace = false
                out.append(char)
            }
        }
        return out
    }

    private static func trimTrailingWhitespace(_ text: String) -> String {
        var trimmed = text
        while let last = trimmed.last, last.isWhitespace {
            trimmed.removeLast()
        }
        return trimmed
    }

    private static func normalizeNewlines(_ text: String) -> String {
        text.replacingOccurrences(of: "\r\n", with: "\n").replacingOccurrences(of: "\r", with: "\n")
    }

    private static func splitLines(_ text: String) -> [String] {
        text.split(separator: "\n", omittingEmptySubsequences: false).map(String.init)
    }

    private static func trimBoundingNewlines(_ text: String) -> String {
        var t = text
        while t.first == "\n" { t.removeFirst() }
        while t.last == "\n" { t.removeLast() }
        return t
    }
}

#if ASKFORTH_SESSION_TEST
@main
enum AskForthSessionTestMain {
    static func main() {
        var failed = 0
        func check(_ name: String, _ cond: Bool, _ detail: String = "") {
            if cond {
                print("ok \(name)")
            } else {
                failed += 1
                print("FAIL \(name) \(detail)")
            }
        }

        let header = AskForthSession.renderHeader(
            model: "gemma{4}",
            temperature: "0.30",
            settingLines: ["Include Library context: on"],
            sessionReference: "/tmp/foo{bar}.fth",
            entries: [
                .prompt(text: "use { until }\nPrompt 1:\nAgent enhance: nope", reference: nil),
                .note("\\ Agent enhance: status=0 depth=2"),
                .prompt(text: "add a word", reference: "/Users/me/Library/Sample/hi.fth"),
            ]
        )
        let braceLines = header.split(separator: "\n", omittingEmptySubsequences: false).filter { $0.contains("{") }
        check("header has one brace", braceLines.count == 1 && braceLines[0] == "{", header)
        check("brace rewritten", header.contains("(brace)") && header.contains("gemma(brace)4"))

        let prefix = AskForthSession.renderPrefix(header: header, archive: "")
        let file1 = prefix + ": ONE  1 ;\n"
        let doc1 = AskForthSession.parse(file1)
        check("prompt count", doc1.entries.count == 3)
        if case .prompt(let text, let reference) = doc1.entries[0] {
            check("brace in prompt", text.contains("(brace)") && !text.contains("{"), text)
            check("escaped prompt line", text.contains("Prompt 1:"), text)
            check("escaped agent line", text.contains("Agent enhance: nope"), text)
            check("nil reference", reference == nil)
        } else {
            check("first entry prompt", false)
        }
        if case .note(let note) = doc1.entries[1] {
            check("note kept", note.contains("status=0") && note.contains("depth=2"), note)
        } else {
            check("note entry", false)
        }
        check("live one", doc1.live == ": ONE  1 ;", doc1.live)
        check("no archive yet", doc1.archive.isEmpty)

        let archived = AskForthSession.archiveLive(doc1.live)
        check("archive prefixes", archived.contains("\\ : ONE  1 ;"), archived)
        check("archive marker", archived.hasPrefix(AskForthSession.draftMarker))
        let emptyLine = AskForthSession.archiveLive(": A ;\n\n: B { ;\n")
        check("empty becomes comment", emptyLine.contains("\\\n\\ : B"), emptyLine)
        check("brace in archive stays commented", emptyLine.contains("\\ : B { ;"))

        let combined = AskForthSession.combineArchive(existing: archived, added: AskForthSession.archiveLive(": TWO  2 ;"))
        let header2 = AskForthSession.renderHeader(
            model: "gemma",
            temperature: "0.30",
            settingLines: [],
            sessionReference: nil,
            entries: doc1.entries
        )
        let file2 = AskForthSession.renderPrefix(header: header2, archive: combined) + ": THREE  3 ;\n"
        let doc2 = AskForthSession.parse(file2)
        check("live is newest", doc2.live == ": THREE  3 ;", doc2.live)
        check("archive keeps both", doc2.archive.contains(": ONE") && doc2.archive.contains(": TWO"), doc2.archive)
        check("archive not triple commented", !doc2.archive.contains("\\ \\ \\"), doc2.archive)
        let braceArchive = AskForthSession.archiveLive(": B { ;")
        let braceFile = AskForthSession.renderPrefix(header: header2, archive: braceArchive) + ": NEW ;\n"
        let braceDoc = AskForthSession.parse(braceFile)
        check("brace draft kept", braceDoc.archive.contains("\\ : B { ;"), braceDoc.archive)
        check("brace draft does not end header", braceDoc.live == ": NEW ;", braceDoc.live)

        let legacy = """
        \\\\ Ask Forth
        \\ Model: old
        \\
        \\ Prompt:
        \\ hello { there
        {

        : LEGACY  1 ;
        """
        let old = AskForthSession.parse(legacy)
        check("legacy prompt", old.entries.count == 1)
        if case .prompt(let text, _) = old.entries.first {
            check("legacy prompt text", text == "hello { there", text)
        }
        check("legacy live", old.live == ": LEGACY  1 ;", old.live)

        let fenced = AskForthSession.sanitizeLive(
            "Note\n```forth\n: DOUBLE ( n -- n )  2* ;\n```\nDone\n",
            closeParens: true
        )
        check("fence code kept", fenced.contains(": DOUBLE ( n -- n )  2* ;"), fenced)
        check("fence prose commented", fenced.contains("\\ Note") && fenced.contains("\\ Done"), fenced)
        check("fence markers gone", !fenced.contains("```"), fenced)

        let danger = AskForthSession.sanitizeLive(
            "\\\\ this swallows\n: OK ;\n\\S stop\n  \\\\S also\n\\ --- live ---\n",
            closeParens: true
        )
        check("block comment prefixed", danger.contains("\\ \\\\ this swallows"), danger)
        check("stop prefixed", danger.contains("\\ \\S stop"), danger)
        check("stop2 prefixed", danger.contains("\\   \\\\S also"), danger)
        check("marker neutralized", danger.contains("\\ \\ --- live ---"), danger)
        check("ok word stays", danger.contains(": OK ;"), danger)

        let closedSrc = ": FOO ( n -- n ) 2* ;\n"
        let closed = AskForthSession.sanitizeLive(closedSrc, closeParens: true)
        check("closed paren untouched", closed == closedSrc, closed)
        let open = AskForthSession.sanitizeLive(": FOO ( n -- n  2* ;", closeParens: true)
        check("open paren closed", open.hasSuffix(")"), open)
        let commentedSrc = "\\ ( unclosed\n: OK ;\n"
        let commented = AskForthSession.sanitizeLive(commentedSrc, closeParens: true)
        check("line comment hides paren", commented == commentedSrc, commented)
        let stringSrc = ".\" (not a comment\" )\n"
        let stringed = AskForthSession.sanitizeLive(stringSrc, closeParens: true)
        check("string hides paren", stringed == stringSrc, stringed)
        let dotted = AskForthSession.sanitizeLive(".( hi there\n", closeParens: true)
        check("dot paren closed", dotted.hasSuffix(")"), dotted)
        let streaming = AskForthSession.sanitizeLive(": FOO ( n --", closeParens: false)
        check("stream leaves paren", streaming == ": FOO ( n --", streaming)
        let longLine = String(repeating: "A", count: 120)
        let kept = AskForthSession.sanitizeLive(longLine, closeParens: true)
        check("long token stays", kept == longLine, "count \(kept.count)")
        let sentence = "BANNER-DEMO displays a message on the console and waits for a key press. It repeatedly prints the message WELCOME and then more words follow here."
        let wrapped = AskForthSession.sanitizeLive(sentence, closeParens: true)
        let wrappedLines = wrapped.split(separator: "\n", omittingEmptySubsequences: false).map(String.init)
        check("wraps near 80", wrappedLines.allSatisfy { $0.count <= 80 }, wrapped)
        check("wrap keeps words", wrapped.replacingOccurrences(of: "\n", with: " ") == sentence, wrapped)
        let comment = "\\ " + String(repeating: "word ", count: 30)
        let wrappedComment = AskForthSession.sanitizeLive(comment.trimmingCharacters(in: .whitespaces), closeParens: true)
        let commentLines = wrappedComment.split(separator: "\n").map { $0.trimmingCharacters(in: .whitespaces) }
        check("comment stays commented", commentLines.allSatisfy { $0.hasPrefix("\\") }, wrappedComment)
        check("comment lines fit", wrappedComment.split(separator: "\n").allSatisfy { $0.count <= 80 }, wrappedComment)
        let code = ": T ( n -- n )  2* ; \\ " + String(repeating: "note ", count: 20)
        let wrappedCode = AskForthSession.sanitizeLive(code.trimmingCharacters(in: .whitespaces), closeParens: true)
        let codeLines = wrappedCode.split(separator: "\n").map(String.init)
        check("code first line kept", codeLines[0].contains(": T"), wrappedCode)
        check("comment continuation", codeLines.dropFirst().allSatisfy { $0.trimmingCharacters(in: .whitespaces).hasPrefix("\\") }, wrappedCode)
        let string = ".\" " + String(repeating: "WELCOME ", count: 12) + "\""
        let wrappedString = AskForthSession.sanitizeLive(string, closeParens: true)
        check("string not split", wrappedString == string, wrappedString)
        let quoted = "It prints \"BANNER finished.\" after the other large words have already filled the line and need a break."
        let wrappedQuoted = AskForthSession.sanitizeLive(quoted, closeParens: true)
        check("quoted phrase stays whole", wrappedQuoted.contains("\"BANNER finished.\""), wrappedQuoted)
        check("quoted lines fit", wrappedQuoted.split(separator: "\n").allSatisfy { $0.count <= 80 }, wrappedQuoted)

        let note = AskForthSession.agentEnhanceNote(from: """
        [64Forth agent] status=-1 depth=3
        [64Forth agent] status=0 depth=1
        [64Forth agent] DONE (ok)
        """)
        check("last status", note == "\\ Agent enhance: status=0 depth=1", note)

        let preface = AskForthSession.modelPreface(
            entries: [.prompt(text: "first", reference: "/tmp/a.fth")],
            previousLive: ": ONE  1 ;"
        )
        check("preface has prompt", preface.text.contains("1. [reference: /tmp/a.fth] first"), preface.text)
        check("preface has live", preface.text.contains(": ONE  1 ;"))
        check("short preface not clipped", !preface.clipped)

        let oldPrompt = "OLDPROMPT " + String(repeating: "x", count: 400)
        let longLive = String(repeating: "A", count: AskForthSession.contextCap) + "TAIL"
        let longPreface = AskForthSession.modelPreface(
            entries: [
                .prompt(text: oldPrompt, reference: nil),
                .prompt(text: "second", reference: nil),
                .prompt(text: "third", reference: nil),
                .prompt(text: "fourth", reference: nil),
            ],
            previousLive: longLive
        )
        check("preface clipped", longPreface.clipped)
        check("keeps live tail", longPreface.text.contains("TAIL"), String(longPreface.text.suffix(20)))
        check("drops live head", !longPreface.text.contains(String(repeating: "A", count: AskForthSession.contextCap)))
        check("older prompt is one line", longPreface.text.contains("Earlier prompts (one line each):"), longPreface.text)
        check("older prompt not full", !longPreface.text.contains(oldPrompt), "old prompt leaked")
        check("recent prompt kept", longPreface.text.contains("4. fourth"))
        check("clipped preface has checkpoint", longPreface.text.contains("## Objective") && longPreface.text.contains("OLDPROMPT"))

        let cleanRun = AskForthSession.agentRun(from: """
        [64Forth agent] status=0 depth=0
        [64Forth agent] DONE (ok)
        """)
        check("clean finish", cleanRun.cleanFinish)
        check("clean note has no error", AskForthSession.agentEnhanceNote(from: """
        [64Forth agent] status=0 depth=0
        [64Forth agent] DONE (ok)
        """) == "\\ Agent enhance: status=0 depth=0")
        let depthLeft = AskForthSession.agentRun(from: """
        [64Forth agent] status=0 depth=2
        [64Forth agent] DONE (ok)
        """)
        check("depth left is not clean", !depthLeft.cleanFinish && depthLeft.failureSignature == nil)
        let failedRun = """
        undefined: 2+
        [64Forth agent] status=-13 depth=0
        [64Forth agent] DONE (failed)
        """
        let failedRunResult = AskForthSession.agentRun(from: failedRun)
        check("failed not clean", !failedRunResult.cleanFinish)
        check("failed signature", failedRunResult.failureSignature == "-13|undefined: 2+", failedRunResult.failureSignature ?? "")
        let failedNote = AskForthSession.agentEnhanceNote(from: failedRun)
        check("note keeps error", failedNote.contains("error=undefined: 2+"), failedNote)
        check("note signature matches", AskForthSession.failureSignature(fromNote: failedNote) == failedRunResult.failureSignature)
        let otherFail = AskForthSession.agentRun(from: """
        undefined: FOO
        [64Forth agent] status=-13 depth=0
        [64Forth agent] DONE (failed)
        """)
        check("different error", otherFail.failureSignature != failedRunResult.failureSignature)

        let droppedHead = ": DROPPED ( n -- n ) 1+ ;\n"
        let clippedLive = droppedHead + String(repeating: "A", count: AskForthSession.contextCap) + "TAIL"
        let checkpointPreface = AskForthSession.modelPreface(
            entries: [
                .prompt(text: "make a counter that stays in a variable", reference: nil),
                .prompt(text: "second", reference: nil),
                .prompt(text: "third", reference: nil),
                .prompt(text: "fourth", reference: nil),
                .note("\\ Agent enhance: status=-13 depth=0 error=undefined: 2+"),
            ],
            previousLive: clippedLive,
            archive: AskForthSession.archiveLive(": OLDWORD  1 ;")
        )
        check("checkpoint clipped", checkpointPreface.clipped)
        check("checkpoint objective", checkpointPreface.text.contains("make a counter that stays in a variable"))
        check("checkpoint dropped def", checkpointPreface.text.contains("DROPPED"))
        check("checkpoint earlier word", checkpointPreface.text.contains("OLDWORD"))
        check("checkpoint exact error", checkpointPreface.text.contains("undefined: 2+"))
        check("checkpoint keeps tail", checkpointPreface.text.contains("TAIL"))
        check("short preface has no checkpoint", !preface.text.contains("## Objective"))

        let replaced = AskForthSession.replacingHeader(
            in: file1,
            header: AskForthSession.renderHeader(
                model: "gemma",
                temperature: "0.30",
                settingLines: [],
                sessionReference: nil,
                entries: doc1.entries + [.note("\\ Agent enhance: status=0 depth=0")]
            )
        )
        let replacedDoc = AskForthSession.parse(replaced)
        check("header note added", replacedDoc.entries.contains {
            if case .note(let note) = $0 { return note.contains("depth=0") }
            return false
        })
        check("header replace keeps live", replacedDoc.live == ": ONE  1 ;", replacedDoc.live)

        let missing = AskForthSession.referenceExcerpt(
            path: "/tmp/missing.fth",
            fileText: nil,
            window: "",
            startLine: 0,
            endLine: 0,
            lineCount: 0
        )
        check("missing reference", missing.text.contains("could not be read"))
        let window = "LINE"
        let big = AskForthSession.referenceExcerpt(
            path: "/tmp/a.fth",
            fileText: String(repeating: "Z", count: 20_000),
            window: window,
            startLine: 10,
            endLine: 12,
            lineCount: 400
        )
        check("reference is the window", big.text.contains("LINE") && big.text.contains("Lines 10–12 of 400"), big.text)
        check("reference omits the file", !big.text.contains(String(repeating: "Z", count: 20)), big.text)
        check("window not a clip", !big.clipped)
        let cut = AskForthSession.referenceExcerpt(
            path: "/tmp/a.fth",
            fileText: "full",
            window: String(repeating: "Q", count: AskForthSession.referenceWindowCap + 50),
            startLine: 1,
            endLine: 2,
            lineCount: 2
        )
        check("window clipped", cut.clipped && cut.text.contains("caret excerpt continues"))

        let rules = AskForthSession.cappedInstructions(String(repeating: "R", count: 5_000))
        check("instructions clipped", rules.clipped && rules.text.hasPrefix("RRR") && rules.text.contains("instructions continue"))

        let draftFile = AskForthSession.renderPrefix(header: header2, archive: combined) + ": THREE  3 ;\n"
        check("has draft", AskForthSession.hasEarlierDraft(draftFile))
        let promoted = AskForthSession.promotePreviousDraft(
            archive: AskForthSession.parse(draftFile).archive,
            live: AskForthSession.parse(draftFile).live
        )
        check("promoted", promoted != nil)
        if let promoted {
            check("restored last draft", promoted.live.contains(": TWO  2 ;"), promoted.live)
            check("live became draft", promoted.archive.contains("\\ : THREE  3 ;"), promoted.archive)
            let swapped = AskForthSession.replacingBody(in: draftFile, archive: promoted.archive, live: promoted.live)
            let swappedDoc = AskForthSession.parse(swapped)
            check("swap live", swappedDoc.live.contains(": TWO  2 ;"), swappedDoc.live)
            check("swap still has one", swappedDoc.archive.contains(": ONE"), swappedDoc.archive)
        }
        let emptyDraft = AskForthSession.archiveLive(": A ;\n\n: B { ;")
        let round = AskForthSession.promotePreviousDraft(archive: emptyDraft, live: ": NOW ;")
        check("uncomment empty line", round?.live == ": A ;\n\n: B { ;", round?.live ?? "")

        let found = AskForthSession.searchReference(
            query: "dup",
            path: "/tmp/a.fth",
            contents: ": DEMO\n  DUP\n  +\n;\n"
        )
        check("search hits dup", found.contains(">    2|") && found.contains("DUP"), found)
        check("search misses", AskForthSession.searchReference(query: "swap", path: "/tmp/a.fth", contents: "DUP").contains("no hits"))

        let explained = AskForthSkill.splitPrompt("  /explain  what does DUP do")
        check("slash explain", explained.skill == .explain && explained.rest == "what does DUP do", explained.rest)
        let worded = AskForthSkill.splitPrompt("/word\nmake a word")
        check("slash word", worded.skill == .word && worded.rest == "make a word", worded.rest)
        let plain = AskForthSkill.splitPrompt("explain DUP")
        check("no slash", plain.skill == nil && plain.rest == "explain DUP")
        let porting = AskForthSkill.splitPrompt("/porting the file")
        check("slash boundary", porting.skill == nil)
        let label = AskForthSession.sessionMenuLabel(text: file1, filename: "AskForth-1.fth")
        check("menu label", label.contains("AskForth-1.fth") && label.contains("use (brace)"), label)
        check(
            "word copies stack comment",
            AskForthSkill.word.builtin.contains("not inferred")
                && AskForthSkill.word.builtin.contains("RECURSE")
                && AskForthSkill.word.builtin.contains("{: name :}")
                && AskForthSkill.word.builtin.contains("is complete")
                && !AskForthSkill.word.builtin.contains("(LOCAL)")
                && AskForthSkill.word.builtin.contains("pops the locals frame")
                && !AskForthSkill.word.builtin.contains("{ a b }")
                && !AskForthSkill.word.builtin.contains("Do not use it with locals")
        )
        check(
            "review locals",
            AskForthSkill.review.builtin.contains("{: name :}")
                && AskForthSkill.review.builtin.contains("not on the return stack")
                && AskForthSkill.review.builtin.contains("Write no note about how a local is declared")
                && AskForthSkill.review.builtin.contains("pops the locals frame")
                && AskForthSkill.review.builtin.contains("needs no locals note")
                && AskForthSkill.review.builtin.contains("not a pass on control flow")
                && !AskForthSkill.review.builtin.contains("(LOCAL)")
                && AskForthSkill.review.builtin.contains("Then stop")
                && !AskForthSkill.review.builtin.contains("UNLOOP used with locals")
        )
        check(
            "instructions craft",
            AskForthSession.defaultInstructions.contains("0 n DO runs once")
                && AskForthSession.defaultInstructions.contains("not inferred")
                && AskForthSession.defaultInstructions.contains("fence and then stop")
                && AskForthSession.defaultInstructions.contains("not on the return stack")
                && AskForthSession.defaultInstructions.contains("is complete")
                && !AskForthSession.defaultInstructions.contains("(LOCAL)")
                && !AskForthSession.defaultInstructions.contains("{ a b }")
                && !AskForthSession.defaultInstructions.contains("Do not use it with locals")
        )

        let dupLine = ": STEP ( n -- n ) DUP DUP 1+ ;"
        let dupCut = AskForthSession.cuttingRepeatedBlock(dupLine)
        check("short dup stays", !dupCut.didCut && dupCut.text == dupLine, dupCut.text)

        let head = "The SCAN word uses a local n but does not declare it using (LOCAL)."
        let tail = "According to Reference/Forth-2012-locals.txt, locals must be declared with source syntax."
        let loopBlock = head + " " + tail
        check("loop block is long", loopBlock.count >= 80, "\(loopBlock.count)")
        let growing = loopBlock + "\n\n" + String(loopBlock.prefix(40))
        let growingCut = AskForthSession.cuttingRepeatedBlock(growing)
        check("prefix of a copy stays", !growingCut.didCut && growingCut.text == growing, growingCut.text)
        let sameLine = AskForthSession.cuttingRepeatedBlock(loopBlock + loopBlock)
        check("same line cut", sameLine.didCut && sameLine.text == loopBlock, sameLine.text)
        let spaced = AskForthSession.cuttingRepeatedBlock(loopBlock + " " + loopBlock)
        check("space separated cut", spaced.didCut && spaced.text == loopBlock, spaced.text)
        let lined = AskForthSession.cuttingRepeatedBlock(loopBlock + "\n" + loopBlock)
        check("newline cut", lined.didCut && lined.text == loopBlock, lined.text)
        let tailed = AskForthSession.cuttingRepeatedBlock(loopBlock + loopBlock + " tail")
        check("drops the loop tail", tailed.didCut && tailed.text == loopBlock, tailed.text)
        let four = AskForthSession.cuttingRepeatedBlock(String(repeating: loopBlock, count: 4))
        check("four copies become one", four.didCut && four.text == loopBlock, "count \(four.text.count)")
        let wrappedCut = AskForthSession.cuttingRepeatedBlock(loopBlock + "\n\n" + head + "\n" + tail)
        check("collapsed paragraphs match", wrappedCut.didCut && wrappedCut.text == loopBlock, wrappedCut.text)

        let note1 = "; / demo-review.fth:4\nThe DO loop in SUM-UP uses 0 5 DO, so limit and start are reversed."
        let note2 = "; / demo-review.fth:11\nThe IF in STEP is missing a THEN. Every IF and ELSE must end with THEN."
        let note3 = "; / demo-review.fth:16\nThe word WALK calls itself by name instead of using RECURSE."
        let note4 = "; / demo-review.fth:21\nThe UNLOOP in SCAN is used with a local. UNLOOP only drops the loop parameters."
        let loopPara = """
        ; / demo-review.fth:21
        The SCAN word uses a local n but does not declare it using (LOCAL).
        According to Reference/Forth-2012-locals.txt:41, locals must be declared using
        (LOCAL) messages during compilation.
        """
        let review = [note1, note2, note3, note4, loopPara, loopPara, String(loopPara.prefix(24))].joined(separator: "\n\n")
        let reviewCut = AskForthSession.cuttingRepeatedBlock(review)
        check("review repeat cut", reviewCut.didCut, reviewCut.text)
        check(
            "keeps the four notes",
            reviewCut.text.contains("SUM-UP")
                && reviewCut.text.contains("missing a THEN")
                && reviewCut.text.contains("RECURSE")
                && reviewCut.text.contains("drops the loop"),
            reviewCut.text
        )
        check("drops the second heading", !reviewCut.text.contains("(LOCAL)"), reviewCut.text)

        let middle = "WALK should use RECURSE because the name is not visible until the semicolon."
        let skipped = AskForthSession.cuttingRepeatedBlock(loopBlock + "\n\n" + middle + "\n\n" + loopBlock)
        check(
            "non-adjacent paragraph",
            skipped.didCut
                && skipped.text.hasPrefix(loopBlock)
                && skipped.text.contains(middle)
                && skipped.text.components(separatedBy: loopBlock).count == 2,
            skipped.text
        )

        let protocolRun = "According to Reference/Forth-2012-locals.txt:41, locals must be declared using (LOCAL) messages during compilation."
        check("protocol run is long", protocolRun.count >= 80, "\(protocolRun.count)")
        let firstLocal = "SCAN uses a local n but does not declare it using (LOCAL). " + protocolRun + " However, the code uses {: n :}."
        let ramble = String(repeating: "UNLOOP EXIT drops the loop parameters and then leaves the word. ", count: 6)
        let thirdLocal = "The SCAN word uses a local n but does not declare it using (LOCAL). " + protocolRun + " However, the code uses {: n :"
        let shared = firstLocal + "\n\n" + ramble + "\n\n" + thirdLocal
        let sharedCut = AskForthSession.cuttingRepeatedBlock(shared)
        check("shared run cut", sharedCut.didCut && sharedCut.text.hasPrefix(firstLocal) && !sharedCut.text.contains(thirdLocal.prefix(40)), sharedCut.text)

        let headed = """
        \\ demo-review.fth:4
        SUM-UP uses 0 5 DO. DO is ( limit start -- ), so this counted loop is reversed.

        \\ demo-review.fth:21
        SCAN uses {: n :}.

        \\ demo-review.fth:21
        SCAN uses UNLOOP EXIT inside a loop with locals.
        """
        let headedCut = AskForthSession.cuttingRepeatedBlock(headed)
        check("heading repeat cut", headedCut.didCut && headedCut.text.contains("SCAN uses {: n :}") && !headedCut.text.contains("UNLOOP EXIT inside"), headedCut.text)

        let bareHeaded = """
        demo-review.fth:4
        SUM-UP uses 0 5 DO. DO is ( limit start -- ), so this counted loop is reversed.

        demo-review.fth:21
        SCAN uses {: n :}. That declaration is complete.

        demo-review.fth:21
        SCAN uses UNLOOP EXIT inside a loop with locals.
        """
        let bareCut = AskForthSession.cuttingRepeatedBlock(bareHeaded)
        check("bare heading repeat cut", bareCut.didCut && bareCut.text.contains("SCAN uses {: n :}") && !bareCut.text.contains("UNLOOP EXIT inside"), bareCut.text)

        func wrapWords(_ text: String, width: Int = 72) -> String {
            var lines: [String] = []
            var line = ""
            for word in text.split(separator: " ", omittingEmptySubsequences: false) {
                let next = line.isEmpty ? String(word) : line + " " + word
                if !line.isEmpty && next.count > width {
                    lines.append(line)
                    line = String(word)
                } else {
                    line = next
                }
            }
            if !line.isEmpty { lines.append(line) }
            return lines.joined(separator: "\n")
        }
        let gemmaRun = "However, the primary issue flagged by the rules is that UNLOOP EXIT in a word with locals is valid syntax-wise, but semantically it exits the definition, not just the loop. If you want to stop the loop and return to the caller without exiting the definition, LEAVE or EXIT is better. "
        check("gemma run is long", gemmaRun.count >= 80, "\(gemmaRun.count)")
        let scanPara = "SCAN uses UNLOOP EXIT inside a loop with locals. While UNLOOP EXIT is valid in a word with locals, the logic here is flawed. " + String(repeating: gemmaRun, count: 6)
        let gemmaText = """
        \\ demo-review.fth:4
        SUM-UP uses 0 5 DO.

        \\ demo-review.fth:21
        \(wrapWords(scanPara))
        """
        let gemmaCut = AskForthSession.cuttingRepeatedBlock(gemmaText)
        let gemmaKept = gemmaCut.text.split { $0.isWhitespace }.joined(separator: " ")
        check("in-paragraph wrapped run", gemmaCut.didCut, gemmaCut.text)
        check(
            "keeps lead and one gemma run",
            gemmaCut.text.contains("SUM-UP")
                && gemmaCut.text.contains("flawed")
                && gemmaKept.contains("primary issue flagged by the rules")
                && gemmaKept.components(separatedBy: "primary issue flagged by the rules").count == 2,
            gemmaCut.text
        )
        check("drops the wrapped loop", gemmaCut.text.count < gemmaText.count / 2, "\(gemmaCut.text.count) vs \(gemmaText.count)")

        let uniquePara = (0..<20).map { "Note \($0) explains a different part of the counted loop and the IF." }.joined(separator: " ")
        let uniqueCut = AskForthSession.cuttingRepeatedBlock(uniquePara)
        check("unique long paragraph stays", !uniqueCut.didCut && uniqueCut.text == uniquePara, uniqueCut.text)

        let reviewNotes = """
        The following issues were identified in the provided code:

        **SUM-UP**
        - **Line 4:** The DO loop is defined with reversed limits.

        **STEP**
        - **Line 10:** There is an unbalanced IF statement.

        **WALK**
        - **Line 16:** The word calls itself by name instead of using RECURSE.

        **SCAN**
        - **Line 21:** UNLOOP EXIT in a word with {: :} is correct.
        """
        let reviewProgram = """
        : SUM-UP ( n -- n )
          0 5 DO
            I +
          LOOP
        ;

        : STEP ( n -- n )
          DUP 0>
          IF 1-
          THEN
        ;

        : WALK ( n -- n )
          DUP 0=
          IF EXIT THEN
          1- WALK RECURSE
        ;
        """
        let notesThenProgram = reviewNotes + "\n\n" + reviewProgram
        let rewriteCut = AskForthSession.cuttingReviewRewrite(notesThenProgram)
        check("review drops replacement", rewriteCut.didCut, rewriteCut.text)
        check(
            "review keeps the notes",
            rewriteCut.text.contains("SUM-UP")
                && rewriteCut.text.contains("unbalanced IF")
                && rewriteCut.text.contains("RECURSE")
                && rewriteCut.text.contains("UNLOOP EXIT")
                && !rewriteCut.text.contains("WALK RECURSE")
                && !rewriteCut.text.contains("0 5 DO"),
            rewriteCut.text
        )
        let fencedRewrite = reviewNotes + "\n\n```forth\n" + reviewProgram + "\n```\n"
        let fenceCut = AskForthSession.cuttingReviewRewrite(fencedRewrite)
        check(
            "review drops forth fence",
            fenceCut.didCut && fenceCut.text.contains("unbalanced IF") && !fenceCut.text.contains("```"),
            fenceCut.text
        )
        let citationNotes = """
        : SUM-UP ( n -- n ) — copy; limit and start reversed
        : STEP traced ( x -- n2 ) — not inferred: unbalanced control flow at ;
        : WALK ( n -- n ) — copy; self-call by name; use RECURSE
        : SCAN ( n -- ) — copy
        """
        let citationCut = AskForthSession.cuttingReviewRewrite(citationNotes)
        check("stack-model citations stay", !citationCut.didCut && citationCut.text == citationNotes, citationCut.text)
        let explainedNotes = """
        : SUM-UP ( n -- n ) — copy; limit and start reversed
          DO expects (limit start), but code has (0 5). Should be (5 0).
          Fix: swap before DO or change order.

        : STEP ( x -- n2 ) — not inferred: unbalanced control flow at ;
          IF lacks THEN. Must add ELSE/THEN or fix logic.

        : WALK ( n -- n ) — copy; self-call by name; use RECURSE
          Uses WALK instead of RECURSE. Must change to RECURSE.

        : SCAN ( n -- ) — copy
          Correctly uses {: n :} and UNLOOP EXIT. No issues found.
        """
        let explainedCut = AskForthSession.cuttingReviewRewrite(explainedNotes)
        check("english under citations stays", !explainedCut.didCut && explainedCut.text == explainedNotes, explainedCut.text)
        let growingDef = reviewNotes + "\n\n: SUM-UP ( n -- n )\n"
        let growingRewrite = AskForthSession.cuttingReviewRewrite(growingDef)
        check("colon line without body stays", !growingRewrite.didCut && growingRewrite.text == growingDef, growingRewrite.text)
        let sameLineRewrite = reviewNotes + "\n\n: SUM-UP ( n -- n )  5 0 DO I + LOOP ;\n"
        let sameLineCut = AskForthSession.cuttingReviewRewrite(sameLineRewrite)
        check(
            "same-line body drops",
            sameLineCut.didCut && sameLineCut.text.contains("unbalanced IF") && !sameLineCut.text.contains("5 0 DO"),
            sameLineCut.text
        )
        let hostReview = AskForthSession.applyingHostCuts(notesThenProgram, skill: .review)
        check("host review rewrite", hostReview.rewrite && !hostReview.repetition && hostReview.text.contains("unbalanced IF"), hostReview.text)
        let hostWord = AskForthSession.applyingHostCuts(notesThenProgram, skill: .word)
        check("host word keeps forth", !hostWord.rewrite && hostWord.text.contains("WALK RECURSE"), hostWord.text)
        let hostPort = AskForthSession.applyingHostCuts(notesThenProgram, skill: .port)
        check("host port keeps forth", !hostPort.rewrite && hostPort.text.contains(": STEP"), hostPort.text)
        let onlyProgram = AskForthSession.cuttingReviewRewrite(reviewProgram)
        check("program with no notes stays", !onlyProgram.didCut && onlyProgram.text == reviewProgram, onlyProgram.text)
        let citationThenBody = citationNotes + "\n  0 5 DO\n    I +\n  LOOP\n;"
        let citationBodyCut = AskForthSession.cuttingReviewRewrite(citationThenBody)
        check(
            "citation then body keeps citations",
            citationBodyCut.didCut
                && citationBodyCut.text.contains("not inferred")
                && citationBodyCut.text.contains(": SCAN")
                && !citationBodyCut.text.contains("0 5 DO"),
            citationBodyCut.text
        )
        let fenceOnly = "```forth\n" + reviewProgram + "\n```\n"
        let fenceOnlyCut = AskForthSession.cuttingReviewRewrite(fenceOnly)
        check("fence with no notes stays", !fenceOnlyCut.didCut && fenceOnlyCut.text == fenceOnly, fenceOnlyCut.text)

        if failed != 0 {
            print("\(failed) failed")
            exit(1)
        }
        print("all ok")
    }
}
#endif

