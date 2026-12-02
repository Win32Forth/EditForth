//
//  ForthStackCatalog.swift
//  EditForth
//
//  Standard-word stack table for the Stack Picture panel.
//  One row per word that has a single data-stack picture.
//  Arguments are bottom to top. A double (d, ud) is one argument
//  of two cells. The word `x` accepts any one-cell argument.
//  An `x` already on the stack does not satisfy a more specific input.
//
//  Absent on purpose: IF/ELSE/THEN and the other control-flow words,
//  >R R> R@ and the other return-stack words, ?DUP, PICK, ROLL,
//  EXECUTE, CATCH, EVALUATE and the other words whose picture depends
//  on a token or a file, the floating-point word set, and defining
//  words (VARIABLE, CONSTANT, VALUE). Those do not have one picture.
//

import Foundation

struct ForthStackSlot: Equatable {
    var text: String
    var kind: String
    var cells: Int

    init(text: String) {
        self.text = text
        self.kind = ForthStackSlot.kind(of: text)
        self.cells = ForthStackSlot.cells(of: text)
    }

    init(text: String, kind: String, cells: Int) {
        self.text = text
        self.kind = kind
        self.cells = cells
    }

    /// A cell the tracer produced. A literal is a number (`n` or `d`),
    /// and `'A'` is a `char`. Other roles keep their catalog kind.
    static func fromTrace(text: String, cells: Int, literal: Bool) -> ForthStackSlot {
        let kind: String
        if isCharLiteral(text) {
            kind = "char"
        } else if literal || isNumber(text) {
            kind = cells == 2 ? "d" : "n"
        } else {
            kind = ForthStackSlot.kind(of: text)
        }
        return ForthStackSlot(text: text, kind: kind, cells: cells)
    }

    static func isCharLiteral(_ text: String) -> Bool {
        text.count == 3 && text.first == "'" && text.last == "'"
    }

    static func isNumber(_ text: String) -> Bool {
        var stem = text
        if stem.hasPrefix("-") { stem.removeFirst() }
        if stem.hasSuffix(".") { stem.removeLast() }
        return !stem.isEmpty && stem.allSatisfy(\.isNumber)
    }

    /// `x` on the word matches any one-cell stack argument.
    /// A specific word kind matches only that same kind.
    static func matches(have: ForthStackSlot, want: ForthStackSlot) -> Bool {
        guard have.cells == want.cells else { return false }
        if want.kind == "x" { return true }
        return have.kind == want.kind
    }

    static func kind(of text: String) -> String {
        var stem = text.lowercased()
        if stem.first == "+" { stem.removeFirst() }
        while let last = stem.last, last.isNumber {
            stem.removeLast()
        }
        return stem
    }

    static func cells(of text: String) -> Int {
        var stem = text.lowercased()
        if stem.first == "+" { stem.removeFirst() }
        if stem.hasPrefix("ud"), stem.dropFirst(2).allSatisfy(\.isNumber) {
            return 2
        }
        if stem.first == "d", stem.dropFirst().allSatisfy(\.isNumber) {
            return 2
        }
        return 1
    }
}

/// Data stack at a caret, for the Stack Picture pane.
struct ForthStackPicture: Equatable {
    var definition: String
    var word: String
    var partial: String
    var stackText: String
    var slots: [ForthStackSlot]
    var offersWords: Bool
    var note: String

    static let outside = ForthStackPicture(
        definition: "",
        word: "",
        partial: "",
        stackText: "",
        slots: [],
        offersWords: false,
        note: "Outside a colon definition."
    )

    var showsColumns: Bool { !definition.isEmpty }

    var headline: String {
        if definition.isEmpty {
            return note.isEmpty ? ForthStackPicture.outside.note : note
        }
        if !partial.isEmpty {
            return "In : \(definition), typing \(partial)"
        }
        if word.isEmpty {
            return "In : \(definition), at the start"
        }
        return "In : \(definition), after \(word)"
    }
}

struct ForthStackWord: Equatable {
    var name: String
    var comment: String
    var inputs: [ForthStackSlot]
    var outputs: [ForthStackSlot]
    /// The word reads source after its name (`S"`, `CHAR`, `[']`).
    var parsesAhead: Bool

    func fits(_ stack: [ForthStackSlot]) -> Bool {
        guard stack.count >= inputs.count else { return false }
        for (have, want) in zip(stack.suffix(inputs.count), inputs) {
            if !ForthStackSlot.matches(have: have, want: want) { return false }
        }
        return true
    }

    /// The stack after this word. An output name that repeats an input
    /// keeps that argument (`DUP` of a `c-addr` leaves two `c-addr`s).
    func applying(to stack: [ForthStackSlot]) -> [ForthStackSlot]? {
        guard fits(stack) else { return nil }
        var work = stack
        var bound: [String: ForthStackSlot] = [:]
        for input in inputs.reversed() {
            let slot = work.removeLast()
            if bound[input.text] == nil {
                bound[input.text] = slot
            }
        }
        for output in outputs {
            if let kept = bound[output.text] {
                work.append(kept)
            } else {
                work.append(output)
            }
        }
        return work
    }

    static func text(of stack: [ForthStackSlot]) -> String {
        stack.map(\.text).joined(separator: " ")
    }
}

enum ForthStackCatalog {
    /// Name order. Parsing words are included.
    static let words: [ForthStackWord] = loaded.words

    static let problems: [String] = loaded.problems

    static func word(named name: String) -> ForthStackWord? {
        byName[name.uppercased()]
    }

    /// Words whose inputs match the top of `stack`.
    /// A word that consumes more of that top sorts first.
    /// `prefix` keeps names that start with those letters.
    static func fitting(_ stack: [ForthStackSlot], prefix: String = "") -> [ForthStackWord] {
        let stem = prefix.uppercased()
        return words.filter { word in
            word.fits(stack) && (stem.isEmpty || word.name.hasPrefix(stem))
        }.sorted { lhs, rhs in
            if lhs.inputs.count != rhs.inputs.count {
                return lhs.inputs.count > rhs.inputs.count
            }
            return lhs.name < rhs.name
        }
    }

    /// Arguments written bottom to top, such as `c-addr u`.
    static func stack(_ text: String) -> [ForthStackSlot] {
        slots(in: text)
    }

    static func checkFailures() -> [String] {
        var fails = problems
        func fail(_ message: String) { fails.append(message) }

        let lines = ForthStackEffect.patternLines.split(separator: "\n").compactMap { raw -> String? in
            let line = raw.trimmingCharacters(in: .whitespaces)
            if line.isEmpty || line.hasPrefix("#") { return nil }
            return line
        }
        if words.filter({ !$0.parsesAhead }).count != lines.count {
            fail("pattern rows \(words.filter { !$0.parsesAhead }.count) != lines \(lines.count)")
        }
        for line in lines {
            guard let space = line.firstIndex(of: " ") else {
                fail("no name \(line)")
                continue
            }
            let name = String(line[..<space]).uppercased()
            guard let found = word(named: name) else {
                fail("missing \(name)")
                continue
            }
            if found.parsesAhead { fail("\(name) marked parsing") }
            if found.comment != String(line[line.index(after: space)...]).trimmingCharacters(in: .whitespaces) {
                fail("\(name) comment drifted")
            }
        }

        guard let type = word(named: "TYPE"), let dup = word(named: "DUP"),
              let plus = word(named: "+"), let equal = word(named: "="),
              let cr = word(named: "CR"), let compare = word(named: "COMPARE"),
              let stoD = word(named: "S>D"), let dplus = word(named: "D+"),
              let at = word(named: "@"), let quote = word(named: "S\"")
        else {
            fail("missing a checked word")
            return fails
        }

        if type.inputs.map(\.kind) != ["c-addr", "u"] || !type.outputs.isEmpty {
            fail("TYPE picture \(type.comment)")
        }
        if quote.parsesAhead == false || quote.outputs.map(\.kind) != ["c-addr", "u"] {
            fail("S\" picture")
        }
        if word(named: "type")?.name != "TYPE" { fail("lookup is case-sensitive") }
        if word(named: "ZORCH") != nil { fail("ZORCH is in the table") }

        let addr = ForthStackSlot(text: "c-addr")
        let count = ForthStackSlot(text: "u")
        let pair = [addr, count]
        if !type.fits(pair) || type.applying(to: pair) != [] {
            fail("TYPE did not consume c-addr u")
        }
        if equal.fits(pair) { fail("= accepted c-addr u") }
        if !dup.fits([addr]) || dup.applying(to: [addr]) != [addr, addr] {
            fail("DUP did not keep c-addr")
        }
        if dup.fits([]) { fail("DUP fit an empty stack") }
        let sum = plus.applying(to: [ForthStackSlot(text: "n1"), ForthStackSlot(text: "n2")])
        if sum != [ForthStackSlot(text: "n3")] { fail("+\n\(String(describing: sum))") }
        let wide = stoD.applying(to: [ForthStackSlot(text: "n")])
        if wide?.count != 1 || wide?.first?.kind != "d" || wide?.first?.cells != 2 {
            fail("S>D \(String(describing: wide))")
        }
        let fours = (1...4).map { ForthStackSlot(text: "n\($0)") }
        if dplus.fits(fours) { fail("D+ accepted four singles") }
        if !dplus.fits([ForthStackSlot(text: "d1"), ForthStackSlot(text: "d2")]) {
            fail("D+ rejected two doubles")
        }
        let fetched = at.applying(to: [ForthStackSlot(text: "a-addr")])
        if fetched != [ForthStackSlot(text: "x")] { fail("@ \(String(describing: fetched))") }
        if type.fits((fetched ?? []) + [count]) { fail("TYPE accepted x u") }

        let menu = fitting(pair)
        guard let typeAt = menu.firstIndex(where: { $0.name == "TYPE" }),
              let dupAt = menu.firstIndex(where: { $0.name == "DUP" }),
              let crAt = menu.firstIndex(where: { $0.name == "CR" })
        else {
            fail("menu missed TYPE, DUP, or CR")
            return fails
        }
        if !(typeAt < dupAt && dupAt < crAt) { fail("menu order TYPE DUP CR") }
        if menu.contains(where: { $0.name == "=" || $0.name == "COMPARE" }) {
            fail("menu offered = or COMPARE for c-addr u")
        }
        if !compare.fits([addr, count, ForthStackSlot(text: "c-addr2"), ForthStackSlot(text: "u2")]) {
            fail("COMPARE rejected two strings")
        }
        let bare = fitting([])
        if bare.contains(where: { $0.name == "DUP" || $0.name == "TYPE" }) {
            fail("empty stack offered DUP or TYPE")
        }
        if !bare.contains(where: { $0.name == "S\"" }) { fail("empty stack missed S\"") }
        if !cr.fits(pair) || cr.applying(to: pair) != pair { fail("CR changed the stack") }
        return fails
    }

    private static let parsingPictures: [(name: String, comment: String)] = [
        ("S\"", "( -- c-addr u )"),
        ("S\\\"", "( -- c-addr u )"),
        ("C\"", "( -- c-addr )"),
        (".\"", "( -- )"),
        (".(", "( -- )"),
        ("ABORT\"", "( flag -- )"),
        ("[']", "( -- xt )"),
        ("'", "( -- xt )"),
        ("CHAR", "( -- char )"),
        ("[CHAR]", "( -- char )"),
    ]

    private static let loaded: (words: [ForthStackWord], problems: [String]) = load()

    private static let byName: [String: ForthStackWord] = {
        Dictionary(uniqueKeysWithValues: words.map { ($0.name, $0) })
    }()

    private static func load() -> (words: [ForthStackWord], problems: [String]) {
        var rows: [ForthStackWord] = []
        var problems: [String] = []
        var seen = Set<String>()

        func add(name: String, comment: String, parsesAhead: Bool) {
            let key = name.uppercased()
            if seen.contains(key) {
                problems.append("duplicate \(key)")
                return
            }
            guard let parsed = parse(comment) else {
                problems.append("unparsed \(key) \(comment)")
                return
            }
            seen.insert(key)
            rows.append(ForthStackWord(
                name: key,
                comment: parsed.comment,
                inputs: parsed.inputs,
                outputs: parsed.outputs,
                parsesAhead: parsesAhead
            ))
        }

        for raw in ForthStackEffect.patternLines.split(separator: "\n") {
            let line = raw.trimmingCharacters(in: .whitespaces)
            if line.isEmpty || line.hasPrefix("#") { continue }
            guard let space = line.firstIndex(of: " ") else {
                problems.append("no comment on \(line)")
                continue
            }
            let name = String(line[..<space])
            let comment = String(line[line.index(after: space)...]).trimmingCharacters(in: .whitespaces)
            add(name: name, comment: comment, parsesAhead: false)
        }
        for extra in parsingPictures {
            add(name: extra.name, comment: extra.comment, parsesAhead: true)
        }
        rows.sort { $0.name < $1.name }
        return (rows, problems)
    }

    private static func parse(_ comment: String) -> (comment: String, inputs: [ForthStackSlot], outputs: [ForthStackSlot])? {
        var body = comment.trimmingCharacters(in: .whitespacesAndNewlines)
        let wrapped = body.hasPrefix("(") && body.hasSuffix(")")
        if body.hasPrefix("(") { body.removeFirst() }
        if body.hasSuffix(")") { body.removeLast() }
        let parts = body.components(separatedBy: "--")
        guard parts.count >= 2 else { return nil }
        let outputs = parts.dropFirst().joined(separator: "--")
        let shown = wrapped ? comment.trimmingCharacters(in: .whitespacesAndNewlines) : "( \(body.trimmingCharacters(in: .whitespaces)) )"
        return (shown, slots(in: parts[0]), slots(in: outputs))
    }

    private static func slots(in text: String) -> [ForthStackSlot] {
        text.split(whereSeparator: { $0 == " " || $0 == "\t" || $0 == "\n" || $0 == "\r" })
            .map(String.init)
            .filter { !$0.isEmpty && $0 != "|" && $0 != "\\" }
            .map { ForthStackSlot(text: $0) }
    }
}

#if STACK_CATALOG_TEST
@main
enum StackCatalogTestMain {
    static func main() {
        let fails = ForthStackCatalog.checkFailures() + ForthStackEffect.selfCheckFailures()
        print("words \(ForthStackCatalog.words.count)")
        if fails.isEmpty {
            print("ok")
        } else {
            for fail in fails { print("FAIL \(fail)") }
            print("fails \(fails.count)")
        }
    }
}
#endif
