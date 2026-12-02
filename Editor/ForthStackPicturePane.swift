//
//  ForthStackPicturePane.swift
//  EditForth
//
//  Ask Forth pane. The caret in a Forth buffer picks the stack.
//  The word list is the catalog words that fit that stack.
//

import SwiftUI

enum EditorCaretNotice {
    static let name = Notification.Name("EditForth.editorCaret")

    /// AppKit keeps the notification object only when it bridges to `NSObject`.
    /// The tab id travels as a string.
    static func post(tab: UUID) {
        NotificationCenter.default.post(name: name, object: nil, userInfo: ["tab": tab.uuidString])
    }

    static func tabID(_ note: Notification) -> UUID? {
        guard let raw = note.userInfo?["tab"] as? String else { return nil }
        return UUID(uuidString: raw)
    }
}

struct ForthStackPicturePane: View {
    @EnvironmentObject private var workspace: WorkspaceModel
    @State private var focusedTabID: UUID?
    @State private var picture = ForthStackPicture.outside

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 6) {
                Text("Stack Picture")
                    .font(.headline)
                askForthInfoHint(
                    "Stack Picture",
                    """
                    Put the caret in a colon definition in the open .fth, .fs, or .f file. An untitled buffer counts too.

                    The left side is the data stack after the word just before the caret. Arguments read bottom to top, and the top of stack is the rightmost name. The right side lists catalog words whose inputs match that stack. A word that consumes more of the stack is listed first.

                    The caret in the middle of a word stops before that word. The letters already typed keep only the names that start with them.

                    An unknown word, EXECUTE, CATCH, or a path that does not continue clears the list. The list does not insert text.
                    """
                )
                Spacer(minLength: 0)
            }

            if picture.showsColumns {
                Text(picture.headline)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                if !picture.note.isEmpty {
                    Text(picture.note)
                        .font(.caption)
                        .foregroundStyle(picture.offersWords ? Color.secondary : Color.orange)
                        .fixedSize(horizontal: false, vertical: true)
                }
                HStack(alignment: .top, spacing: 8) {
                    stackColumn
                        .frame(minWidth: 100, idealWidth: 140, maxWidth: 200, maxHeight: .infinity)
                    wordColumn
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            } else {
                Text(picture.headline)
                    .font(.body)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .onAppear {
            if focusedTabID == nil {
                focusedTabID = workspace.selectedTabID
            }
            reload()
        }
        .onChange(of: workspace.selectedTabID) { _, id in
            focusedTabID = id
            reload()
        }
        .onReceive(NotificationCenter.default.publisher(for: EditorCaretNotice.name)) { note in
            if let id = EditorCaretNotice.tabID(note) {
                focusedTabID = id
            }
            reload()
        }
    }

    private var stackColumn: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("Stack")
                .font(.caption)
                .foregroundStyle(.secondary)
            ScrollView {
                Text(stackLabel)
                    .font(.system(.body, design: .monospaced))
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(8)
                    .textSelection(.enabled)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .askForthBoxChrome()
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    private var wordColumn: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(wordHeading)
                .font(.caption)
                .foregroundStyle(.secondary)
            ScrollView {
                if picture.offersWords {
                    LazyVStack(alignment: .leading, spacing: 6) {
                        ForEach(menu, id: \.name) { word in
                            VStack(alignment: .leading, spacing: 1) {
                                Text(word.name)
                                    .font(.system(.body, design: .monospaced))
                                Text(word.comment)
                                    .font(.system(.caption, design: .monospaced))
                                    .foregroundStyle(.secondary)
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .textSelection(.enabled)
                        }
                    }
                    .padding(8)
                } else {
                    Text("No words are offered.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(8)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .askForthBoxChrome()
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    private var stackLabel: String {
        if !picture.stackText.isEmpty { return picture.stackText }
        if picture.offersWords { return "( empty )" }
        return "—"
    }

    private var menu: [ForthStackWord] {
        guard picture.offersWords else { return [] }
        return ForthStackCatalog.fitting(picture.slots, prefix: picture.partial)
    }

    private var wordHeading: String {
        guard picture.offersWords else { return "Words" }
        let count = menu.count
        let noun = count == 1 ? "word" : "words"
        if picture.partial.isEmpty {
            return "Words · \(count) \(noun)"
        }
        return "Words starting with \(picture.partial) · \(count) \(noun)"
    }

    private func reload() {
        guard let tab = focusedTab() else {
            picture = ForthStackPicture(
                definition: "",
                word: "",
                partial: "",
                stackText: "",
                slots: [],
                offersWords: false,
                note: "Open a Forth file and put the caret in a colon definition."
            )
            return
        }
        if let url = tab.fileURL {
            let ext = url.pathExtension.lowercased()
            let forth = ext == "fth" || ext == "fs" || ext == "f"
            if !forth {
                picture = ForthStackPicture(
                    definition: "",
                    word: "",
                    partial: "",
                    stackText: "",
                    slots: [],
                    offersWords: false,
                    note: "\(url.lastPathComponent) is not a Forth source file."
                )
                return
            }
        }
        let ns = tab.text as NSString
        let caret = min(max(0, tab.selection.location), ns.length)
        picture = ForthStackEffect.picture(in: tab.text, caretUTF16: caret)
    }

    private func focusedTab() -> EditorTab? {
        if let id = focusedTabID, let tab = workspace.tab(id: id) {
            return tab
        }
        return workspace.selectedTab
    }
}
