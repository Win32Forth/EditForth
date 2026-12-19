//
//  AIAssistantPanel.swift
//  EditForth
//
//  Trailing Ask-Forth inspector. Replies stream into one AskForth-N.fth
//  session until New session. Agent transcript is optional / collapsed.
//

import SwiftUI
import AppKit

struct AIAssistantPanel: View {
    @ObservedObject var model: AIAssistantModel
    @EnvironmentObject private var workspace: WorkspaceModel

    /// Same key as View → Ask Forth / tab-bar inspector button.
    @AppStorage("showAIAssistant") private var showAIAssistant = false
    /// Trailing inspector (true) vs floating Ask Forth window (false).
    @AppStorage("askForthDocked") private var askForthDocked = true
    /// `chat` or `stack`. Chat is the prompt. Stack Picture follows the caret.
    @AppStorage("askForthPane") private var paneRaw = "chat"

    /// Prompt TextEditor height only — agent pane fills whatever is left below the splitter.
    @AppStorage("aiPromptEditorHeight") private var storedPromptHeight = 40.0
    @State private var promptHeight = 40.0
    @State private var promptDragStart: CGFloat?
    @State private var showLibrarySettings = false
    @State private var showModelsSettings = false
    /// Last path component of the Library RAG folder (Library button title).
    @State private var libraryFolderLeaf = ""
    /// Full Library RAG folder path (Library button tooltip).
    @State private var libraryFolderPath = ""

    /// About two lines of monospaced body text.
    private static let promptMinHeight: CGFloat = 36
    private static let promptMaxHeight: CGFloat = 180
    private static let promptDefaultHeight: CGFloat = 40

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: 8) {
                inspectorHeader
                Picker("Ask Forth pane", selection: $paneRaw) {
                    Text("Chat").tag("chat")
                    Text("Stack Picture").tag("stack")
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .help("Chat is the prompt and the agent. Stack Picture follows the caret in the open Forth file.")
            }

            if paneRaw == "stack" {
                ForthStackPicturePane()
                    .padding(.top, 8)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            } else {
                chatSection
                    .padding(.top, 8)
                    .frame(maxWidth: .infinity, alignment: .topLeading)

                AIAssistantVSplitter(
                    onDrag: { translationY in
                        // Drag down grows the prompt; drag up shrinks it (agent takes the rest).
                        let base = promptDragStart ?? promptHeight
                        if promptDragStart == nil { promptDragStart = promptHeight }
                        promptHeight = min(
                            max(base + translationY, Self.promptMinHeight),
                            Self.promptMaxHeight
                        )
                    },
                    onEnd: {
                        promptDragStart = nil
                        storedPromptHeight = Double(promptHeight)
                    }
                )

                agentSection
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            }
        }
        .padding(.horizontal, 10)
        .padding(.top, 10)
        .padding(.bottom, 8)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .onAppear {
            // Older builds stored ~80; clamp down to a two-line default when still large.
            let stored = storedPromptHeight
            let initial = stored > 60 ? Self.promptDefaultHeight : stored
            promptHeight = min(max(initial, Self.promptMinHeight), Self.promptMaxHeight)
            if stored != Double(promptHeight) {
                storedPromptHeight = Double(promptHeight)
            }
            refreshLibraryFolderLeaf()
            model.reloadProfilesFromSettings()
            model.prepareAskForthEnvironment()
            model.detachSessionIfDisplaced(in: workspace)
        }
        .onChange(of: sessionTabPath) { _, _ in
            model.detachSessionIfDisplaced(in: workspace)
        }
        .onChange(of: showLibrarySettings) { _, isOpen in
            if !isOpen {
                refreshLibraryFolderLeaf()
                model.prepareAskForthEnvironment()
            }
        }
        .onChange(of: showModelsSettings) { _, isOpen in
            if !isOpen {
                model.reloadProfilesFromSettings()
                model.prepareAskForthEnvironment()
            }
        }
        .onChange(of: model.includeLibraryContext) { _, _ in
            model.prepareAskForthEnvironment()
        }
        .onChange(of: model.activeProfileID) { _, _ in
            Task { await model.refreshSetupBanner() }
        }
        .sheet(isPresented: $showLibrarySettings) {
            LibraryRAGSettingsSheet()
        }
        .sheet(isPresented: $showModelsSettings) {
            AskForthModelsSettingsSheet(model: model)
        }
    }

    private func refreshLibraryFolderLeaf() {
        let path = ForthLibraryRAGSettings.load().folderPath
        libraryFolderPath = path
        let leaf = URL(fileURLWithPath: path, isDirectory: true).lastPathComponent
        libraryFolderLeaf = leaf.isEmpty ? "—" : leaf
    }

    /// Open `~/Documents/EditForth/AskForth` in Finder (create if missing).
    private func openAskForthOutputFolder() {
        let dir = ForthMenuSupport.userTreeURL.appendingPathComponent("AskForth", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        NSWorkspace.shared.open(dir)
    }

    // MARK: - Header

    private var inspectorHeader: some View {
        HStack(spacing: 6) {
            Text("Ask Forth")
                .font(.headline)
            askForthInfoHint(
                "Ask Forth",
                """
                Chat and Stack Picture share this panel. Chat types a prompt and writes the reply. Stack Picture shows the data stack at the caret and the catalog words that can come next. The list does not insert text.

                Type a prompt and click Ask. The reply is written to Documents/EditForth/AskForth/AskForth-N.fth and opened in the editor. Later Asks keep that same file: earlier drafts stay as line comments, and only the newest section is live Forth. New session keeps the old file and starts a new one on the next Ask. Recent reopens an older AskForth file. Previous draft makes the last commented-out section the live Forth again. Renaming, moving, or Save As of that file also starts a new session; the next Ask creates a new file in the AskForth folder.

                Reference is an optional read-only file already open in the editor. Ask Forth sends the lines around that file's caret, and never writes the file. Changing it does not start a new session.

                Skill adds a short instruction set (/explain, /word, /review, /port). A prompt that starts with one of those slashes uses it for that Ask. Edit the text under Documents/EditForth/Library/AskForth/. Rules in Documents/EditForth/AskForth/INSTRUCTIONS.txt are included on every Ask.

                With Tool agent on, the model may ask one question before it writes. Pick an option or type an answer. It may also search the reference file.

                Agent Enhance Reply runs the latest live section in a headless 64Forth --agent, then replaces that live section. Use INCLUDE in the status strip when you want the session file in the live console. Library defaults to Library/Sample.

                Local Ask needs Ollama (https://ollama.com) running and a chat model (default: ollama pull gemma4:e4b), or llama-server already listening (starter profile: llama.cpp local, http://127.0.0.1:8080/v1). Library Hybrid/Semantic also needs nomic-embed-text — EditForth downloads that automatically when Ollama is available and builds the Library index in the background.

                Pick a saved model profile below (Ollama, llama.cpp, SpaceXAI, local mlx, …). Use Models… to add or edit names, base URLs, and per-profile API keys.
                """
                )
                Spacer()
                Text(model.providerLabel)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                if askForthDocked {
                    Button("Undock") {
                        askForthDocked = false
                    }
                    .font(.caption)
                    .help("Open Ask Forth in a floating window.")
                }
                Button {
                    showAIAssistant = false
                } label: {
                    Image(systemName: "sidebar.trailing")
                        .imageScale(.medium)
                }
                .buttonStyle(.borderless)
                .help("Hide Ask Forth (⌥⌘A)")
                .accessibilityLabel("Hide Ask Forth")
        }
    }

    // MARK: - Chat (prompt only — reply lives in AskForth-N.fth)

    private var chatSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            if !model.setupBanner.isEmpty {
                Text(model.setupBanner)
                    .font(.caption)
                    .foregroundStyle(.orange)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(8)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Color.orange.opacity(0.12))
                    .clipShape(RoundedRectangle(cornerRadius: 6))
                    .accessibilityLabel("Ask Forth setup")
            }

            HStack(spacing: 6) {
                Text("Model")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Picker("", selection: Binding(
                    get: { model.activeProfileID },
                    set: { model.selectProfile(id: $0) }
                )) {
                    ForEach(model.profiles) { profile in
                        Text(profile.name).tag(profile.id)
                    }
                }
                .labelsHidden()
                .frame(maxWidth: .infinity)
                .help("Saved Ask Forth profiles. Switch anytime; details stay in Models….")
                Button("Models…") {
                    showModelsSettings = true
                }
                .font(.caption)
                .help("Add, rename, or edit model profiles (provider, model id, Base URL, API key).")
            }
            Text(model.activeProfileCaption)
                .font(.caption2)
                .foregroundStyle(.secondary)
                .lineLimit(2)
                .help("Active profile provider and endpoint / model summary.")

            HStack(spacing: 6) {
                Toggle("Include Library context", isOn: $model.includeLibraryContext)
                    .font(.caption)
                    .fixedSize(horizontal: true, vertical: false)
                    .onChange(of: model.includeLibraryContext) { _, _ in
                        model.persistLibraryRAG()
                    }
                Button {
                    showLibrarySettings = true
                } label: {
                    Text(libraryFolderLeaf.isEmpty ? "Library…" : "\(libraryFolderLeaf)…")
                        .lineLimit(1)
                        .truncationMode(.middle)
                }
                .font(.caption)
                .help(
                    libraryFolderPath.isEmpty
                        ? "Choose which Library folder to search, and tweak snippet count / context lines / max characters."
                        : "Library folder: \(libraryFolderPath)\nClick to change folder or snippet limits."
                )
                Spacer(minLength: 0)
                askForthInfoHint(
                    "Include Library context",
                    "Leave on for everyday Ask. Pulls matching .fth/.txt/.md/.swift from Library… (default Sample) plus always System/Reference (Forth 2012). Point Library… at the EditForth project for app/UI questions. Best when you want answers that match local samples, docs, and source."
                )
            }

            HStack(spacing: 6) {
                Toggle("Fetch URLs in Prompt", isOn: $model.fetchURLsInPrompt)
                    .font(.caption)
                    .fixedSize(horizontal: true, vertical: false)
                    .onChange(of: model.fetchURLsInPrompt) { _, _ in
                        model.persistURLFetch()
                    }
                Spacer(minLength: 0)
                askForthInfoHint(
                    "Fetch URLs in Prompt",
                    "Leave on when the Prompt has http(s) links, or for word lookups (`DUP`, “what does OPEN-FILE”) so forth-standard.org can auto-boost. Turn off to stay offline aside from Ollama. Ignored while Tool agent is on."
                )
            }

            HStack(spacing: 6) {
                Toggle("Include web search", isOn: $model.includeWebSearch)
                    .font(.caption)
                    .fixedSize(horizontal: true, vertical: false)
                    .onChange(of: model.includeWebSearch) { _, _ in
                        model.persistWebSearch()
                    }
                    .disabled(model.useToolAgent)
                Spacer(minLength: 0)
                askForthInfoHint(
                    "Include web search",
                    "Turn on only when Library isn’t enough (obscure topics, “how do others do X”). Searches DuckDuckGo Lite and adds top hits — default off, uses the network. Disabled while Tool agent is on (the model can call web_search itself)."
                )
            }

            HStack(spacing: 6) {
                Toggle("Tool agent", isOn: $model.useToolAgent)
                    .font(.caption)
                    .fixedSize(horizontal: true, vertical: false)
                    .onChange(of: model.useToolAgent) { _, _ in
                        model.persistToolAgent()
                    }
                Spacer(minLength: 0)
                askForthInfoHint(
                    "Tool agent",
                    "Turn on when you want the model to decide to search, fetch a URL, dig in Library, search the reference file, or ask one question before answering. Slower; needs a tools-capable model (e.g. gemma4:e4b). Use Show Agent Transcript to see tool steps. Default off — skip for ordinary Ask."
                )
            }

            VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 6) {
                Text("Session")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Text(model.askOutputFileName ?? "New on next Ask")
                    .font(.caption)
                    .lineLimit(1)
                    .truncationMode(.middle)
                    .help(model.askOutputFileURL?.path ?? "The next Ask creates AskForth-N.fth.")
                Spacer(minLength: 4)
            }
            HStack(spacing: 6) {
                Menu("Recent") {
                    let choices = model.recentSessionChoices()
                    if choices.isEmpty {
                        Button("No AskForth files") {}
                            .disabled(true)
                    } else {
                        ForEach(choices) { choice in
                            Button(choice.label) {
                                model.openRecentSession(path: choice.path, workspace: workspace)
                            }
                        }
                    }
                }
                .font(.caption)
                .fixedSize()
                .disabled(model.isBusy)
                .help("Reopen an AskForth file. The label is the first prompt. The next Ask continues that file.")
                Button("Previous draft") {
                    model.promotePreviousDraft(in: workspace)
                }
                .font(.caption)
                .disabled(model.isBusy || !model.sessionHasEarlierDraft(in: workspace))
                .help("Make the last commented-out draft the live section. The current live section becomes a comment.")
                Button("New session") {
                    model.startNewSession()
                }
                .font(.caption)
                .disabled(model.isBusy || model.askOutputFileURL == nil)
                .help("Keep this AskForth file and start the next Ask in a new file. Does not delete the previous file.")
            }
            }

            HStack(spacing: 6) {
                Text("Reference")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                askForthInfoHint(
                    "Reference",
                    "Open a source file in the editor, then choose it here. Ask Forth sends the lines around that file's caret and does not write the file. The choice stays until you pick (none). Recent reopens an older session. Previous draft restores the last commented-out answer. New session starts a new file on the next Ask."
                )
                Picker("Reference", selection: referenceSelection) {
                    Text("(none)").tag("")
                    ForEach(referenceChoices) { choice in
                        Text(choice.label).tag(choice.path)
                    }
                }
                .labelsHidden()
                .pickerStyle(.menu)
                .frame(maxWidth: .infinity)
                .help("Read-only file already open in the editor. Ask Forth sends the lines around its caret and never writes it. With Tool agent on, search_reference can look up other lines. Changing this does not start a new session or rewrite earlier prompts.")
            }

            if model.hasPendingQuestion {
                VStack(alignment: .leading, spacing: 6) {
                    Text(model.pendingQuestion)
                        .font(.caption)
                        .fixedSize(horizontal: false, vertical: true)
                    ForEach(model.pendingOptions, id: \.self) { option in
                        Button(option) {
                            model.submitPendingAnswer(option)
                        }
                        .font(.caption)
                    }
                    HStack(spacing: 6) {
                        TextField("Or type an answer", text: $model.pendingAnswerDraft)
                            .textFieldStyle(.roundedBorder)
                            .onSubmit {
                                model.submitPendingAnswer(model.pendingAnswerDraft)
                            }
                        Button("Answer") {
                            model.submitPendingAnswer(model.pendingAnswerDraft)
                        }
                        .disabled(model.pendingAnswerDraft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    }
                }
                .padding(8)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color.orange.opacity(0.12))
                .clipShape(RoundedRectangle(cornerRadius: 6))
                .help("The model asked one question. Pick an option or type an answer. Stop cancels the Ask.")
            }

            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 8) {
                    Text("Prompt")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .fixedSize(horizontal: true, vertical: false)
                    // Label and menu stay one row. A narrow inspector must not
                    // drop the menu under the word Skill.
                    HStack(spacing: 4) {
                        Text("Skill")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                            .fixedSize(horizontal: true, vertical: false)
                        Menu {
                            Button("(none)") { model.skillRaw = "" }
                            ForEach(AskForthSkill.allCases) { skill in
                                Button(skill.title) { model.skillRaw = skill.rawValue }
                            }
                        } label: {
                            Text(AskForthSkill(rawValue: model.skillRaw)?.title ?? "(none)")
                                .font(.caption)
                        }
                        .menuStyle(.button)
                        .fixedSize(horizontal: true, vertical: false)
                        .onChange(of: model.skillRaw) { _, _ in
                            model.persistSkill()
                        }
                        .help("Instruction set for this Ask. A prompt that starts with /explain, /word, /review, or /port uses that skill instead. Edit Documents/EditForth/Library/AskForth/<skill>.txt. Documents/EditForth/AskForth/INSTRUCTIONS.txt is included on every Ask.")
                    }
                    .fixedSize(horizontal: true, vertical: false)
                    .layoutPriority(1)
                    askForthInfoHint(
                        "Skill",
                        """
                        (none) adds no skill. The Ask uses the usual Forth assistant rules. Documents/EditForth/AskForth/INSTRUCTIONS.txt is still included.

                        Explain names each word in the request, gives its stack effect ( before -- after ), and says what it does. A short example stays in a line comment.

                        Word writes small loadable colon definitions. Each word does one job, is named as a verb, and has a stack comment right after the name. A Stack model comment marked copy is copied. A line marked not inferred stays not inferred. Cells are 64-bit. A buffer uses CREATE / ALLOT. Locals are {: name :}.

                        Review comments on the reference file: stack effects, undefined words, and control flow. The notes stay in the Ask Forth reply, with path:line when a line number is available.

                        Port writes the request as EditForth / 64Forth (ANS-style, 64-bit cells). It prefers high-level Forth and CREATE / ALLOT. After boot the search order is FORTH FORTH. A word it cannot map is named, and a missing name is left unnamed.

                        A prompt that starts with /explain, /word, /review, or /port uses that skill for this Ask. The menu is the default when the prompt has no slash. Edit the text in Documents/EditForth/Library/AskForth/<skill>.txt.
                        """,
                        boldTerms: ["(none)", "Explain", "Word", "Review", "Port"]
                    )
                    .fixedSize()
                    .layoutPriority(1)
                    Spacer(minLength: 0)
                    Button("Output folder") {
                        openAskForthOutputFolder()
                    }
                    .font(.caption)
                    .help("Show the Ask Forth output folder. Ask Forth result files accumulate and should be cleaned up occasionally.")
                }
                TextEditor(text: $model.prompt)
                    .font(.system(.body, design: .monospaced))
                    .scrollContentBackground(.hidden)
                    .padding(6)
                    .frame(height: promptHeight)
                    .askForthBoxChrome()
            }
            HStack(alignment: .top, spacing: 8) {
                VStack(alignment: .leading, spacing: 2) {
                    if let name = model.askOutputFileName {
                        Text("Output: \(name)")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    Text(model.status.isEmpty ? " " : model.status)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                if model.isBusy {
                    Button("Stop") {
                        model.stop()
                    }
                    .help("Cancel the current Ask, Enhance, or headless agent run. Stops EditForth’s request; unload the model or stop the local server if generation continues there.")
                    .keyboardShortcut(.cancelAction)
                }
                Button(askButtonTitle) {
                    model.ask(workspace: workspace)
                }
                .keyboardShortcut(.return, modifiers: [.command])
                .disabled(model.isBusy || model.prompt.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                .buttonStyle(.borderedProminent)
            }
        }
    }

    /// Path of the open session tab. Changes when that tab is renamed or Save As'd.
    private var sessionTabPath: String {
        guard let id = model.askOutputTabID,
              let tab = workspace.tab(id: id) else { return "" }
        return tab.fileURL?.standardizedFileURL.path ?? ""
    }

    private struct AskForthReferenceChoice: Identifiable {
        var id: String { path }
        var path: String
        var label: String
    }

    /// Open file tabs only. The session file is excluded. Duplicate names show the parent folder.
    private var referenceChoices: [AskForthReferenceChoice] {
        let session = model.askOutputFileURL?.standardizedFileURL.path
        var rows: [(path: String, leaf: String)] = []
        var seen = Set<String>()
        for tab in workspace.tabs {
            guard let url = tab.fileURL?.standardizedFileURL else { continue }
            let path = url.path
            if path == session || seen.contains(path) { continue }
            seen.insert(path)
            rows.append((path, url.lastPathComponent))
        }
        var counts: [String: Int] = [:]
        for row in rows {
            counts[row.leaf, default: 0] += 1
        }
        return rows.map { row in
            let label: String
            if counts[row.leaf, default: 0] > 1 {
                let parent = URL(fileURLWithPath: row.path).deletingLastPathComponent().lastPathComponent
                label = parent.isEmpty ? row.path : "\(parent)/\(row.leaf)"
            } else {
                label = row.leaf
            }
            return AskForthReferenceChoice(path: row.path, label: label)
        }
    }

    private var referenceSelection: Binding<String> {
        Binding(
            get: {
                let path = model.referenceFilePath
                guard !path.isEmpty else { return "" }
                let standard = URL(fileURLWithPath: path).standardizedFileURL.path
                if referenceChoices.contains(where: { $0.path == standard }) { return standard }
                return ""
            },
            set: { newValue in
                model.referenceFilePath = newValue
                model.persistReferenceFile()
            }
        )
    }

    private var askButtonTitle: String {
        if !model.isBusy { return "Ask" }
        if model.reply.isEmpty { return "Asking…" }
        return "Streaming…"
    }

    private var enhanceButtonTitle: String {
        guard model.isBusy else { return "Agent Enhance Reply" }
        let s = model.status.lowercased()
        if s.contains("enhanc") { return "Enhancing…" }
        if s.contains("agent") { return "Evaluating…" }
        return "Enhancing…"
    }

    // MARK: - Agent

    private var agentSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 4) {
                Text("64Forth Agent")
                    .font(.caption)
                    .fontWeight(.semibold)
                    .foregroundStyle(.secondary)
                askForthInfoHint(
                    "64Forth Agent",
                    "Agent Enhance Reply evaluates the latest live Forth in a headless 64Forth --agent (Autoload on), then asks the model for an improved answer. The previous live section stays in the file as line comments. Only the new section is loaded by INCLUDE. The transcript stays in this panel. Ask Forth does not modify the Reference file."
                )
            }

            HStack(alignment: .center, spacing: 10) {
                Button(enhanceButtonTitle) {
                    model.evalReplyAndAgentFix(workspace: workspace)
                }
                .disabled(model.isBusy || model.reply.isEmpty)
                .help("Run the latest live section in a headless 64Forth --agent (Autoload on), then replace that section with an improved answer. Earlier drafts stay as line comments. Does not type into the live console — use INCLUDE on the session file when you want it loaded.")

                if model.isBusy {
                    Button("Stop") {
                        model.stop()
                    }
                    .help("Cancel the current Ask, Enhance, or headless agent run.")
                }

                Toggle("Show Agent Transcript", isOn: $model.showAgentTranscript)
                    .font(.caption)
                    .help("Show the headless --agent eval output and Tool agent steps (→ web_search / ← …). Turn on when debugging Enhance or Tool agent; leave off to save panel space.")
                    .onChange(of: model.showAgentTranscript) { _, _ in
                        model.persistShowAgentTranscript()
                    }
            }

            if model.showAgentTranscript {
                Text("Agent transcript")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                ScrollView {
                    Text(model.agentTranscript.isEmpty ? " " : model.agentTranscript)
                        .font(.system(.caption, design: .monospaced))
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .textSelection(.enabled)
                }
                .padding(6)
                .askForthBoxChrome()
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if !model.agentTranscript.isEmpty {
                Text("Transcript ready (\(model.agentTranscript.count) chars) — turn on Show Agent Transcript to read it.")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}

// MARK: - Model profiles sheet

private struct AskForthModelsSettingsSheet: View {
    @ObservedObject var model: AIAssistantModel
    @Environment(\.dismiss) private var dismiss

    @State private var profiles: [AskForthModelProfile] = []
    @State private var selectedID: UUID?
    @State private var revealAPIKey = false
    @State private var draftKey = ""
    @State private var keyStatus = ""
    @State private var formError = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Ask Forth models")
                .font(.title2.weight(.semibold))

            Text("Save named profiles for Ollama and OpenAI-compatible endpoints. The Ask Forth panel picker switches among these without retyping Base URL or model id. Each OpenAI-compatible profile has its own Keychain API key.")
                .font(.callout)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)

            HStack(alignment: .top, spacing: 16) {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Profiles")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    List(selection: $selectedID) {
                        ForEach(profiles) { profile in
                            VStack(alignment: .leading, spacing: 2) {
                                Text(profile.name)
                                    .font(.body)
                                Text(profile.caption)
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                                    .lineLimit(1)
                                    .truncationMode(.middle)
                            }
                            .tag(profile.id)
                        }
                    }
                    .frame(minWidth: 200, maxWidth: 240, minHeight: 220)
                    .listStyle(.bordered)

                    HStack(spacing: 8) {
                        Button("Add") { addProfile() }
                        Button("Duplicate") { duplicateSelected() }
                            .disabled(selectedID == nil)
                        Button("Delete") { deleteSelected() }
                            .disabled(selectedID == nil || profiles.count <= 1)
                    }
                    .font(.caption)
                }

                VStack(alignment: .leading, spacing: 10) {
                    if let binding = selectedBinding {
                        profileEditor(binding)
                    } else {
                        Text("Select a profile to edit.")
                            .font(.callout)
                            .foregroundStyle(.secondary)
                            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .topLeading)
            }

            if !formError.isEmpty {
                Text(formError)
                    .font(.caption)
                    .foregroundStyle(.red)
            }

            HStack {
                Spacer()
                Button("Done") {
                    commitAndDismiss()
                }
                .keyboardShortcut(.defaultAction)
                .buttonStyle(.borderedProminent)
            }
            .padding(.top, 4)
        }
        .padding(20)
        // Tall enough for OpenAI fields (Base URL + API key + Temperature) with room to grow.
        .frame(width: 720, height: 600)
        .onAppear {
            profiles = AskForthLLMSettings.loadProfiles()
            selectedID = model.activeProfileID
            if selectedID == nil {
                selectedID = profiles.first?.id
            }
            refreshKeyUI()
        }
        .onChange(of: selectedID) { _, _ in
            draftKey = ""
            revealAPIKey = false
            refreshKeyUI()
            formError = ""
        }
    }

    private var selectedBinding: Binding<AskForthModelProfile>? {
        guard let id = selectedID,
              let idx = profiles.firstIndex(where: { $0.id == id }) else { return nil }
        return $profiles[idx]
    }

    @ViewBuilder
    private func profileEditor(_ binding: Binding<AskForthModelProfile>) -> some View {
        let profile = binding.wrappedValue
        VStack(alignment: .leading, spacing: 10) {
            labeledField("Name") {
                TextField("Profile name", text: binding.name)
                    .textFieldStyle(.roundedBorder)
            }
            labeledField("Provider") {
                Picker("", selection: binding.provider) {
                    ForEach(AskForthLLMProvider.allCases) { p in
                        Text(p.menuTitle).tag(p)
                    }
                }
                .labelsHidden()
                .help(profile.provider.help)
            }
            labeledField("Model") {
                TextField(profile.provider.modelPlaceholder, text: binding.model)
                    .textFieldStyle(.roundedBorder)
                    .font(.system(.body, design: .monospaced))
                    .help(profile.provider.modelHelp)
            }
            labeledField("Temperature") {
                HStack(spacing: 10) {
                    Slider(
                        value: Binding(
                            get: { binding.wrappedValue.temperature },
                            set: { binding.wrappedValue.temperature = AskForthLLMSettings.clampTemperature($0) }
                        ),
                        in: AskForthLLMSettings.temperatureRange,
                        step: 0.05
                    )
                    Text(String(format: "%.2f", profile.temperature))
                        .font(.system(.body, design: .monospaced))
                        .frame(minWidth: 44, alignment: .trailing)
                }
                .help("Lower (e.g. 0.2–0.4) for steadier Forth; higher for more variety. EditForth default is 0.3. Sent on every Ask / Enhance request so the server default is not used.")
            }
            labeledField("Context window") {
                Picker("", selection: Binding(
                    get: { binding.wrappedValue.contextTokens },
                    set: { binding.wrappedValue.contextTokens = AskForthLLMSettings.clampContextTokens($0) }
                )) {
                    ForEach(AskForthLLMSettings.contextChoices, id: \.self) { tokens in
                        Text(AskForthLLMSettings.contextLabel(tokens)).tag(tokens)
                    }
                }
                .labelsHidden()
                .pickerStyle(.menu)
                .help("Ollama options.num_ctx. This is the token budget for the prompt and the reply together. 32K matches qwen2.5-coder:7b. 256K matches qwen3.5:4b. On this 24 GB Mac, keep qwen3.8:27b at 8K or 16K. OpenAI-compatible calls do not send this value. llama.cpp uses the -c you passed to llama-server; this menu does not change that.")
            }
            if profile.provider == .ollama || profile.provider == .llamaCpp {
                labeledField("Thinking") {
                    Toggle("Think before answering", isOn: binding.thinking)
                        .help(profile.provider == .ollama
                              ? "Sent as Ollama's think field when this model supports thinking. New profiles start on, matching qwen3.5. Off skips the reasoning trace so the context budget stays with the definition and the kernel transcript. Models such as qwen2.5-coder have no thinking control; Ask Forth omits the field so Ollama does not return HTTP 400."
                              : "Sent to llama-server as chat_template_kwargs. Off sets enable_thinking false and reasoning_effort off, so Qwen does not fill the reply with a reasoning trace. On asks the model to think first.")
                }
            }
            if profile.provider == .llamaCpp {
                labeledField("Base URL") {
                    TextField(AskForthLLMSettings.defaultLlamaCppBaseURL, text: binding.baseURL)
                        .textFieldStyle(.roundedBorder)
                        .font(.system(.body, design: .monospaced))
                        .help("llama-server OpenAI root. This profile defaults to http://127.0.0.1:8080/v1. A llama-server started with no --port listens on 9931: set http://127.0.0.1:9931/v1. EditForth does not start the server.")
                }
                apiKeyFields(profile, optional: true)
            }
            if profile.provider == .openAICompatible {
                labeledField("Base URL") {
                    TextField(AskForthLLMSettings.defaultOpenAIBaseURL, text: binding.baseURL)
                        .textFieldStyle(.roundedBorder)
                        .font(.system(.body, design: .monospaced))
                        .help("OpenAI-compatible root, e.g. https://api.x.ai/v1 or http://127.0.0.1:1234/v1. For local MLX, start a server first (see Ask-Forth.md): source ~/mlx-forth-venv/bin/activate && python -m mlx_lm.server --model <path> --host 127.0.0.1 --port 1234. An LM Studio chat window alone is not enough.")
                }
                apiKeyFields(profile, optional: false)
            }
            Spacer(minLength: 0)
        }
    }

    @ViewBuilder
    private func apiKeyFields(_ profile: AskForthModelProfile, optional: Bool) -> some View {
        labeledField(optional ? "API key (optional)" : "API key") {
            HStack(spacing: 8) {
                Group {
                    if revealAPIKey {
                        TextField("paste key, then Save", text: $draftKey)
                    } else {
                        SecureField("paste key, then Save", text: $draftKey)
                    }
                }
                .textFieldStyle(.roundedBorder)
                .font(.system(.body, design: .monospaced))
                .help(optional
                      ? "Only if you started llama-server with --api-key. Leave empty otherwise."
                      : "Keychain for this profile. SpaceXAI also accepts XAI_API_KEY in the environment.")
                Button(revealAPIKey ? "Hide" : "Show") {
                    revealAPIKey.toggle()
                }
                Button("Save") {
                    saveKey(for: profile.id)
                }
                .disabled(draftKey.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                Button("Clear") {
                    clearKey(for: profile.id)
                }
                .disabled(!AskForthLLMSettings.hasKeychainAPIKey(for: profile.id))
            }
        }
        if !keyStatus.isEmpty {
            Text(keyStatus)
                .font(.caption2)
                .foregroundStyle(.secondary)
        }
    }

    private func labeledField<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.caption)
                .foregroundStyle(.secondary)
            content()
        }
    }

    private func refreshKeyUI() {
        guard let id = selectedID,
              let profile = profiles.first(where: { $0.id == id }),
              profile.provider == .openAICompatible || profile.provider == .llamaCpp else {
            keyStatus = ""
            return
        }
        if AskForthLLMSettings.hasKeychainAPIKey(for: id) {
            keyStatus = "Key saved in Keychain for this profile"
        } else if profile.provider == .openAICompatible,
                  ProcessInfo.processInfo.environment["XAI_API_KEY"]?.isEmpty == false {
            keyStatus = "No Keychain key — XAI_API_KEY env will be used if set"
        } else if profile.provider == .llamaCpp {
            keyStatus = "No API key — fine unless llama-server was started with --api-key"
        } else {
            keyStatus = "No API key for this profile"
        }
    }

    private func saveKey(for id: UUID) {
        do {
            try AskForthLLMSettings.saveAPIKey(draftKey, for: id)
            draftKey = ""
            revealAPIKey = false
            refreshKeyUI()
            formError = ""
        } catch {
            formError = error.localizedDescription
        }
    }

    private func clearKey(for id: UUID) {
        do {
            try AskForthLLMSettings.deleteAPIKey(for: id)
            draftKey = ""
            refreshKeyUI()
            formError = ""
        } catch {
            formError = error.localizedDescription
        }
    }

    private func addProfile() {
        persistProfiles()
        let profile = AskForthModelProfile(
            name: "New profile",
            provider: .ollama,
            model: AskForthLLMSettings.defaultOllamaModel
        )
        profiles.append(profile)
        selectedID = profile.id
        persistProfiles()
    }

    private func duplicateSelected() {
        guard let id = selectedID,
              let src = profiles.first(where: { $0.id == id }) else { return }
        persistProfiles()
        var copy = src
        copy.id = UUID()
        copy.name = src.name.hasSuffix(" copy") ? src.name : "\(src.name) copy"
        profiles.append(copy)
        selectedID = copy.id
        if (src.provider == .openAICompatible || src.provider == .llamaCpp),
           let key = AskForthLLMSettings.keychainAPIKey(for: src.id) {
            // Copy Keychain secret only when it came from Keychain (not env-only).
            try? AskForthLLMSettings.saveAPIKey(key, for: copy.id)
        }
        persistProfiles()
        refreshKeyUI()
    }

    private func deleteSelected() {
        guard let id = selectedID, profiles.count > 1 else { return }
        profiles.removeAll { $0.id == id }
        AskForthLLMSettings.saveProfiles(profiles)
        try? AskForthLLMSettings.deleteAPIKey(for: id)
        if AskForthLLMSettings.activeProfileID == id {
            AskForthLLMSettings.activeProfileID = profiles.first?.id
        }
        selectedID = AskForthLLMSettings.activeProfileID ?? profiles.first?.id
        refreshKeyUI()
    }

    private func persistProfiles() {
        // Normalize empty names.
        for i in profiles.indices {
            let trimmed = profiles[i].name.trimmingCharacters(in: .whitespacesAndNewlines)
            if trimmed.isEmpty {
                switch profiles[i].provider {
                case .ollama:
                    profiles[i].name = "Ollama \(profiles[i].model)"
                case .llamaCpp:
                    profiles[i].name = "llama.cpp"
                case .openAICompatible:
                    profiles[i].name = "OpenAI \(profiles[i].model)"
                }
            }
        }
        AskForthLLMSettings.saveProfiles(profiles)
        if let id = selectedID {
            AskForthLLMSettings.selectProfile(id: id)
        }
    }

    private func commitAndDismiss() {
        persistProfiles()
        model.reloadProfilesFromSettings()
        dismiss()
    }
}

/// Circled-i button. Opens a dialog with the full help text.
/// `boldTerms` are drawn in bold. NSAlert's own text cannot mix fonts.
func askForthInfoHint(_ title: String, _ text: String, boldTerms: [String] = []) -> some View {
    Button {
        let alert = NSAlert()
        alert.messageText = title
        alert.alertStyle = .informational
        alert.addButton(withTitle: "OK")
        if boldTerms.isEmpty {
            alert.informativeText = text
        } else {
            alert.accessoryView = infoTextAccessory(text, boldTerms: boldTerms)
        }
        if let window = NSApp.keyWindow ?? NSApp.mainWindow {
            alert.beginSheetModal(for: window)
        } else {
            alert.runModal()
        }
    } label: {
        Image(systemName: "info.circle")
            .imageScale(.medium)
    }
    .buttonStyle(.plain)
    .foregroundStyle(.secondary)
    .accessibilityLabel("Help")
}

/// Wrapping label used when an info dialog needs bold words.
/// Matches the size of NSAlert's informative text.
private func infoTextAccessory(_ text: String, boldTerms: [String]) -> NSView {
    let size = NSFont.smallSystemFontSize
    let font = NSFont.systemFont(ofSize: size)
    let bold = NSFont.boldSystemFont(ofSize: size)
    let attributed = NSMutableAttributedString(
        string: text,
        attributes: [
            .font: font,
            .foregroundColor: NSColor.labelColor
        ]
    )
    let ns = text as NSString
    for term in boldTerms where !term.isEmpty {
        var search = NSRange(location: 0, length: ns.length)
        while search.length > 0 {
            let found = ns.range(of: term, options: [], range: search)
            if found.location == NSNotFound { break }
            if infoTermIsWhole(ns, found) {
                attributed.addAttribute(.font, value: bold, range: found)
            }
            let next = found.location + max(found.length, 1)
            search = NSRange(location: next, length: ns.length - next)
        }
    }
    let width: CGFloat = 400
    let label = NSTextField(wrappingLabelWithString: text)
    label.attributedStringValue = attributed
    label.preferredMaxLayoutWidth = width
    let fitted = attributed.boundingRect(
        with: CGSize(width: width, height: 10_000),
        options: [.usesLineFragmentOrigin, .usesFontLeading]
    )
    let height = max(label.intrinsicContentSize.height, ceil(fitted.height))
    label.frame = NSRect(x: 0, y: 0, width: width, height: max(height, 1))
    return label
}

/// True when `range` is not sitting inside a longer word.
private func infoTermIsWhole(_ text: NSString, _ range: NSRange) -> Bool {
    func isWordChar(_ index: Int) -> Bool {
        guard index >= 0, index < text.length else { return false }
        guard let scalar = UnicodeScalar(text.character(at: index)) else { return false }
        return CharacterSet.alphanumerics.contains(scalar)
    }
    return !isWordChar(range.location - 1) && !isWordChar(range.location + range.length)
}

// MARK: - Library RAG settings sheet

private struct LibraryRAGSettingsSheet: View {
    @Environment(\.dismiss) private var dismiss
    @State private var settings = ForthLibraryRAGSettings.load()
    @State private var indexStatus: String = ""
    @State private var isRebuildingIndex = false

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Library context")
                .font(.title2.weight(.semibold))

            Text("Ask Forth searches this folder for .fth / .txt / .md / .swift excerpts matching your prompt. Default is Documents/EditForth/Library/Sample. You can point at the EditForth project (Editor/, Docs/) for app questions — heavy folders like .git, DerivedData, and finetune are skipped. System/Reference (Forth 2012 + stack-effects cheat sheet) is always searched too. Hybrid/Semantic use nomic-embed-text via local Ollama; the index auto-updates when the folder or files change (or use Rebuild Index…).")
                .font(.callout)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)

            VStack(alignment: .leading, spacing: 6) {
                Text("Folder")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                HStack(spacing: 8) {
                    TextField("Library folder path", text: $settings.folderPath)
                        .textFieldStyle(.roundedBorder)
                        .font(.system(.body, design: .monospaced))
                    Button("Choose…") {
                        chooseFolder()
                    }
                }
            }

            VStack(alignment: .leading, spacing: 6) {
                Text("Retrieve mode")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                HStack(spacing: 8) {
                    Picker("Retrieve mode", selection: $settings.retrieveMode) {
                        ForEach(ForthLibraryRetrieveMode.allCases, id: \.self) { mode in
                            Text(mode.displayName).tag(mode)
                        }
                    }
                    .pickerStyle(.segmented)
                    .labelsHidden()
                    askForthInfoHint(
                        "Retrieve mode",
                        """
                        Keyword scores the prompt's words against the Library files. It does not use an embed index.

                        Semantic ranks passages by meaning with nomic-embed-text through local Ollama. Prepare… or Rebuild Index… builds that index. If the index is missing, or the embed fails, Ask uses keyword search instead.

                        Hybrid is the usual choice. It blends the Semantic score with the Keyword score, and a passage that matches both ranks higher. It uses the same embed index. If that index is missing, or the embed fails, Ask uses keyword search until the index is ready.
                        """,
                        boldTerms: ["Keyword", "Semantic", "Hybrid"]
                    )
                    .fixedSize()
                }
            }

            HStack(alignment: .top, spacing: 16) {
                stepperField(
                    title: "Max snippets",
                    help: "How many file excerpts to include",
                    value: $settings.maxSnippets,
                    range: 1...40
                )
                stepperField(
                    title: "Context lines",
                    help: "Lines above/below each hit (keyword windows)",
                    value: $settings.contextLines,
                    range: 2...40
                )
                stepperField(
                    title: "Max characters",
                    help: "Hard cap on Library text sent to the model",
                    value: $settings.maxChars,
                    range: 2000...64000,
                    step: 1000
                )
            }

            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 8) {
                    Button(isRebuildingIndex ? "Working…" : "Prepare…") {
                        prepareEmbeddings()
                    }
                    .disabled(isRebuildingIndex)
                    .help("Download nomic-embed-text if missing, then build/refresh the Library embed index (background-friendly).")
                    Button(isRebuildingIndex ? "Indexing…" : "Rebuild Index…") {
                        rebuildEmbedIndex()
                    }
                    .disabled(isRebuildingIndex)
                    .help("Force a full re-embed of Sample + Reference (including the stack-effects cheat sheet).")
                    Text(indexStatus)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(3)
                }
            }

            HStack {
                Button("Reset Defaults") {
                    settings = ForthLibraryRAGSettings(
                        folderPath: ForthLibraryRAGSettings.defaultFolderPath,
                        maxSnippets: 12,
                        contextLines: 12,
                        maxChars: 16_000,
                        retrieveMode: .hybrid
                    )
                }
                Spacer()
                Button("Cancel") {
                    dismiss()
                }
                .keyboardShortcut(.cancelAction)
                Button("Save") {
                    let previous = ForthLibraryRAGSettings.load()
                    settings.save()
                    let folderChanged = previous.folderPath != settings.folderPath
                    let modeNeedsEmbed = settings.retrieveMode != .keyword
                    dismiss()
                    // Pull nomic if needed and refresh index when Hybrid/Semantic needs it.
                    if modeNeedsEmbed,
                       folderChanged || ForthLibraryEmbedIndex.needsRefresh(settings: settings) {
                        AskForthLibraryPrepare.startIfNeeded(settings: settings)
                    }
                }
                .keyboardShortcut(.defaultAction)
                .buttonStyle(.borderedProminent)
            }
        }
        .padding(20)
        .frame(width: 660)
        .onAppear { refreshIndexStatus() }
    }

    private func refreshIndexStatus() {
        if let store = ForthLibraryEmbedIndex.load(), !store.isEmpty {
            let when = store.builtAt.formatted(date: .abbreviated, time: .shortened)
            indexStatus = "Index: \(store.chunks.count) chunks · \(store.model) · \(when)"
        } else {
            indexStatus = "No embed index yet — Prepare… or open Ask Forth (needs Ollama)"
        }
    }

    private func prepareEmbeddings() {
        isRebuildingIndex = true
        indexStatus = "Preparing…"
        settings.save()
        let snap = settings
        AskForthLibraryPrepare.startIfNeeded(settings: snap) { note in
            Task { @MainActor in
                if !note.isEmpty {
                    indexStatus = note
                }
                if !AskForthLibraryPrepare.isBusy {
                    isRebuildingIndex = false
                    refreshIndexStatus()
                    if indexStatus.hasPrefix("No embed") , !note.isEmpty {
                        indexStatus = note
                    }
                }
            }
        }
        // If startIfNeeded no-op'd because already running, still clear busy when that finishes.
        Task {
            while AskForthLibraryPrepare.isBusy {
                try? await Task.sleep(nanoseconds: 400_000_000)
            }
            await MainActor.run {
                isRebuildingIndex = false
                refreshIndexStatus()
            }
        }
    }

    private func rebuildEmbedIndex() {
        isRebuildingIndex = true
        indexStatus = "Starting…"
        let folderPath = settings.folderPath
        Task {
            do {
                // Ensure embed model exists, then full rebuild.
                let client = AskForthEmbeddingClient()
                if await AskForthOllamaBootstrap.isReachable(),
                   !(await AskForthOllamaBootstrap.hasModel(client.model)) {
                    try await AskForthOllamaBootstrap.pullModel(client.model) { note in
                        Task { @MainActor in indexStatus = note }
                    }
                }
                var snap = ForthLibraryRAGSettings.load()
                snap.folderPath = folderPath
                let store = try await ForthLibraryEmbedIndex.buildOrRefresh(
                    settings: snap,
                    client: client,
                    forceFullRebuild: true,
                    progress: { note in
                        Task { @MainActor in
                            indexStatus = note
                        }
                    }
                )
                await MainActor.run {
                    isRebuildingIndex = false
                    let when = store.builtAt.formatted(date: .abbreviated, time: .shortened)
                    indexStatus = "Index: \(store.chunks.count) chunks · \(store.model) · \(when)"
                }
            } catch {
                await MainActor.run {
                    isRebuildingIndex = false
                    indexStatus = "Index failed: \(error.localizedDescription)"
                }
            }
        }
    }

    private func stepperField(
        title: String,
        help: String,
        value: Binding<Int>,
        range: ClosedRange<Int>,
        step: Int = 1
    ) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.caption)
                .foregroundStyle(.secondary)
                .help(help)
            Stepper(value: value, in: range, step: step) {
                Text("\(value.wrappedValue)")
                    .font(.system(.body, design: .monospaced))
                    .frame(minWidth: 56, alignment: .leading)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func chooseFolder() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.allowsMultipleSelection = false
        panel.canCreateDirectories = false
        panel.message = "Choose the Library folder for Ask Forth context"
        panel.directoryURL = settings.folderURL
        if panel.runModal() == .OK, let url = panel.url {
            settings.folderPath = url.path
        }
    }
}

// MARK: - Box chrome

extension View {
    /// Visible border so Prompt / Agent boxes read as fields.
    func askForthBoxChrome() -> some View {
        self
            .background(Color(nsColor: .textBackgroundColor))
            .clipShape(RoundedRectangle(cornerRadius: 6))
            .overlay(
                RoundedRectangle(cornerRadius: 6)
                    .strokeBorder(Color(nsColor: .separatorColor), lineWidth: 1)
            )
    }
}

// MARK: - Horizontal splitter (chat ↔ agent)

/// Drag handle between Prompt and 64Forth agent; drag up to shrink the prompt (agent fills the rest).
private struct AIAssistantVSplitter: View {
    static let height: CGFloat = 10

    var onDrag: (CGFloat) -> Void
    var onEnd: () -> Void

    var body: some View {
        ZStack {
            Rectangle()
                .fill(Color(nsColor: .separatorColor).opacity(0.55))
            Rectangle()
                .fill(Color(nsColor: .separatorColor))
                .frame(height: 2)
            Rectangle()
                .fill(Color.clear)
                .contentShape(Rectangle())
                .onHover { inside in
                    if inside {
                        NSCursor.resizeUpDown.push()
                    } else {
                        NSCursor.pop()
                    }
                }
                .gesture(
                    DragGesture(minimumDistance: 1, coordinateSpace: .global)
                        .onChanged { value in
                            onDrag(value.translation.height)
                        }
                        .onEnded { _ in
                            onEnd()
                        }
                )
        }
        .frame(height: Self.height)
        .frame(maxWidth: .infinity)
        .padding(.vertical, 4)
        .accessibilityLabel("Resize Ask Forth prompt")
        .accessibilityAddTraits(.isButton)
    }
}
