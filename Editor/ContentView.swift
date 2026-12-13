//
//  ContentView.swift
//  64Edit
//
//  Created by Tom Zimmer on 9/29/26.
//

import SwiftUI
import AppKit

/// Single-window workspace: tab bar + editor + shared Forth console.
struct ContentView: View {
    @EnvironmentObject private var workspace: WorkspaceModel
    @EnvironmentObject private var forth: ForthConnectionManager
    @AppStorage("editorFontSize") private var fontSize = 13.0
    /// Persisted console height — written on drag end / clamp, not every drag tick.
    @AppStorage("consolePaneHeight") private var storedConsoleHeight = 160.0
    /// Live split height while dragging (avoids UserDefaults I/O flash per tick).
    @State private var consoleHeight = 160.0
    /// View → Show Forth Console (status, transcript, command line, debug toolbar).
    @AppStorage("showForthChrome") private var showForthChrome = true
    /// View → Show Line Numbers.
    @AppStorage("showLineNumbers") private var showLineNumbers = true
    /// View → Wrap at Column: `off` | `window` | `column`.
    @AppStorage("editorWrapMode") private var wrapMode = "off"
    /// Character columns when mode is `column` (preset or Other…).
    @AppStorage("editorWrapColumn") private var wrapColumn = 100
    @State private var gotoObserver: NSObjectProtocol?
    /// Horizontal center of the selected tab, in the tab strip. Used to scroll it into view.
    @State private var selectedTabMidX: CGFloat = -1
    @State private var dragStartHeight: CGFloat?
    @State private var debugKeys = DebugKeyMonitor()
    /// After cold start settles, allow auto-reveal (do not pop chrome for Engine down alone).
    @State private var chromeAutoRevealReady = false
    /// Fraction of editor width for the left pane while split (0.2…0.8).
    @AppStorage("editorSplitFraction") private var splitFraction = 0.5
    @State private var liveSplitFraction: CGFloat?
    @State private var splitDragStartFraction: CGFloat?
    /// View → Ask Forth — trailing AI assistant inspector (local Ollama).
    @AppStorage("showAIAssistant") private var showAIAssistant = false
    /// Ask Forth trailing inspector (true) vs floating window (false).
    @AppStorage("askForthDocked") private var askForthDocked = true
    /// Persisted Ask Forth panel width (points).
    @AppStorage("aiPanelWidth") private var storedAIPanelWidth = 340.0
    @State private var aiPanelWidth = 340.0
    @State private var aiWidthDragStart: CGFloat?
    @StateObject private var aiAssistant = AIAssistantModel()
    /// Left file-list width. Starts at the PWA's 220pt column.
    @AppStorage("fileListWidth") private var storedFileListWidth = 220.0
    @State private var fileListWidth = 220.0
    @State private var fileListDragStart: CGFloat?
    @StateObject private var fileList = FileListModel()

    private static let consoleMinHeight: CGFloat = 88
    private static let editorMinHeight: CGFloat = 120
    private static let splitMinPaneWidth: CGFloat = 160
    private static let aiPanelMinWidth: CGFloat = 260
    private static let fileListMinWidth: CGFloat = 140
    /// Editor column keeps at least this much when the file list is dragged.
    private static let fileListEditorMin: CGFloat = 240

    /// Ask Forth may grow until the editor pane still has `splitMinPaneWidth`.
    private static func aiPanelMaxWidth(forWindowWidth width: CGFloat) -> CGFloat {
        max(Self.aiPanelMinWidth, width - EditorHSplitter.width - Self.splitMinPaneWidth)
    }

    var body: some View {
        GeometryReader { geo in
            let maxConsole = max(
                Self.consoleMinHeight,
                geo.size.height - Self.editorMinHeight - ConsoleSplitter.height
            )
            let clampedConsole = min(max(consoleHeight, Self.consoleMinHeight), maxConsole)
            let askReserve = (showAIAssistant && askForthDocked)
                ? EditorHSplitter.width + max(aiPanelWidth, Self.aiPanelMinWidth)
                : 0
            let fileListMax = max(
                Self.fileListMinWidth,
                geo.size.width - EditorHSplitter.width - Self.fileListEditorMin - askReserve
            )
            let clampedFileList = min(max(fileListWidth, Self.fileListMinWidth), fileListMax)
            let rightWidth = geo.size.width - EditorHSplitter.width - clampedFileList
            let aiMaxW = Self.aiPanelMaxWidth(forWindowWidth: rightWidth)
            let clampedAIWidth = min(max(aiPanelWidth, Self.aiPanelMinWidth), aiMaxW)

            VStack(spacing: 0) {
                workspaceStatusBar

                HStack(spacing: 0) {
                    FileListSidebar(model: fileList, workspace: workspace)
                        .frame(width: clampedFileList)

                    EditorHSplitter(
                        label: "Resize file list",
                        onDrag: { translationX in
                            let base = fileListDragStart ?? clampedFileList
                            if fileListDragStart == nil { fileListDragStart = clampedFileList }
                            let next = min(
                                max(base + translationX, Self.fileListMinWidth),
                                fileListMax
                            )
                            fileListWidth = next
                        },
                        onEnd: {
                            fileListDragStart = nil
                            storedFileListWidth = Double(fileListWidth)
                        }
                    )

                    VStack(spacing: 0) {
                        tabBar

                        HStack(spacing: 0) {
                            editorArea
                                .frame(maxWidth: .infinity, maxHeight: .infinity)

                            if showAIAssistant, askForthDocked {
                                EditorHSplitter(
                                    onDrag: { translationX in
                                        let base = aiWidthDragStart ?? clampedAIWidth
                                        if aiWidthDragStart == nil { aiWidthDragStart = clampedAIWidth }
                                        // Splitter is left of the panel: drag left grows Ask Forth.
                                        let next = min(
                                            max(base - translationX, Self.aiPanelMinWidth),
                                            aiMaxW
                                        )
                                        aiPanelWidth = next
                                    },
                                    onEnd: {
                                        aiWidthDragStart = nil
                                        storedAIPanelWidth = Double(aiPanelWidth)
                                    }
                                )
                                .accessibilityLabel("Resize Ask Forth")

                                AIAssistantPanel(model: aiAssistant)
                                    .frame(width: clampedAIWidth)
                                    .frame(maxHeight: .infinity)
                            }
                        }
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .onAppear {
                            aiPanelWidth = max(storedAIPanelWidth, Self.aiPanelMinWidth)
                            AskForthWindowController.shared.onRequestHide = {
                                showAIAssistant = false
                            }
                            syncAskForthWindow()
                        }
                        .onChange(of: showAIAssistant) { _, _ in
                            syncAskForthWindow()
                        }
                        .onChange(of: askForthDocked) { _, _ in
                            syncAskForthWindow()
                        }
                        .onChange(of: geo.size.width) { _, _ in
                            if aiPanelWidth > aiMaxW {
                                aiPanelWidth = aiMaxW
                                storedAIPanelWidth = Double(aiMaxW)
                            }
                        }

                        consoleChrome(clampedConsole: clampedConsole, maxConsole: maxConsole)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            .onChange(of: geo.size.height) { _, _ in
                guard showForthChrome else { return }
                if consoleHeight > maxConsole {
                    consoleHeight = maxConsole
                    storedConsoleHeight = maxConsole
                }
            }
            .onChange(of: showForthChrome) { _, show in
                guard show else { return }
                // Restore a usable height if storage/clamp left the pane collapsed.
                if consoleHeight < Self.consoleMinHeight {
                    consoleHeight = max(storedConsoleHeight, Self.consoleMinHeight)
                }
                // Console became visible — connect or launch companion (next turn so
                // ping’s @Published writes are not inside this view update).
                DispatchQueue.main.async { forth.ping() }
            }
        }
        .background(WindowChrome(url: workspace.representedFileURL))
        .onAppear {
            consoleHeight = storedConsoleHeight
            fileListWidth = storedFileListWidth
            installGotoObserver()
            // Visible console (docked or undocked) → auto-start companion.
            // Hidden (Show Forth Console off) → connect only if already listening;
            // do not launch; user can Start Forth after showing the console.
            // Defer off the appear/update pass — ping/start publish ObservableObject
            // state and would warn if run inline.
            let chrome = showForthChrome
            DispatchQueue.main.async {
                if chrome {
                    forth.ping()
                } else {
                    forth.start()
                }
            }
            debugKeys.attach(forth: forth, workspace: workspace)
            // File opens / pending-goto / initial untitled are owned by AppDelegate.attach
            // (runs from SixtyFourEditApp) so we do not create a stray Untitled tab first.
            // Delay auto-reveal so cold "Engine down" / connect-failed does not force chrome.
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.75) {
                chromeAutoRevealReady = true
            }
        }
        .onDisappear {
            if let gotoObserver {
                DistributedNotificationCenter.default().removeObserver(gotoObserver)
                self.gotoObserver = nil
            }
            debugKeys.remove()
        }
        .onReceive(
            NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)
        ) { _ in
            workspace.handlePendingGoto()
        }
        .onChange(of: forth.debugLocation) { _, loc in
            guard let loc else { return }
            // dbg-map offsets are file bytes. A dirty buffer will not line up,
            // so fall back to the name near the VIEW line instead of a wrong wash.
            let dirty = workspace.findTab(matching: loc.path)?.isDirty ?? false
            if dirty, loc.len > 0, !workspace.debugDirtySpanNoted {
                workspace.debugDirtySpanNoted = true
                forth.noteInfo("debug highlight: buffer has unsaved edits — using the word name, not the file span")
            }
            if !dirty {
                workspace.debugDirtySpanNoted = false
            }
            workspace.applyDebugLocation(
                path: loc.path,
                line: loc.line,
                name: loc.name,
                off: dirty ? 0 : loc.off,
                len: dirty ? 0 : loc.len
            )
            if forth.isDebugSessionArmed {
                DispatchQueue.main.async { EditorFocus.request() }
            }
        }
        .onChange(of: forth.isDebugSessionArmed) { _, armed in
            if armed {
                revealForthChromeIfNeeded()
                // Drop console-field focus; DEBUG pauses reject executeCommand anyway.
                DispatchQueue.main.async { EditorFocus.request() }
            } else {
                workspace.clearDebugHighlights()
            }
        }
        // Do not reveal on isConnected alone — that would undo Hide on every launch
        // when 64Forth is already running. Reveal on DEBUG, console traffic, or errors.
        .onChange(of: forth.consoleLines.count) { _, _ in
            revealForthChromeIfNeeded()
        }
        .onChange(of: forth.consoleFillSeq) { _, _ in
            revealForthChromeIfNeeded()
        }
        .onChange(of: forth.lastError) { _, err in
            if err != nil {
                revealForthChromeIfNeeded()
            }
        }
        .onChange(of: forth.viewMissSeq) { _, _ in
            let word = forth.viewMissWord
            guard !word.isEmpty else { return }
            DispatchQueue.main.async {
                FindSupport.searchSource(for: word)
            }
        }
        .onChange(of: forth.editOpenRequestSeq) { _, _ in
            // Bare EDIT from the companion — Open panel lives in EditForth (cwd after CHDIR).
            NSApp.activate(ignoringOtherApps: true)
            workspace.openPanel(startDirectory: forth.panelStartURL)
        }
        .onChange(of: forth.floadOpenRequestSeq) { _, _ in
            // Bare FLOAD/INCLUDE — Load panel in EditForth at companion cwd, then INCLUDED.
            NSApp.activate(ignoringOtherApps: true)
            ForthMenuSupport.presentFload(forth: forth)
        }
        .onChange(of: forth.chdirOpenRequestSeq) { _, _ in
            // Bare CHDIR — folder panel in EditForth, then CHDIR "path".
            NSApp.activate(ignoringOtherApps: true)
            ForthMenuSupport.presentChdir(forth: forth)
        }
        .onChange(of: workspace.selectedTabID) { _, _ in
            workspace.ensureSplitPanesDistinct()
        }
    }

    /// Persistently show Forth chrome when companion activity arrives while hidden.
    /// Require an active sock — ⌘-click with Forth down falls back to in-file find
    /// and must not pop the console (lastError / "Hyper: not connected" note).
    private func revealForthChromeIfNeeded() {
        guard chromeAutoRevealReady, !showForthChrome, forth.isConnected else { return }
        showForthChrome = true
    }

    // MARK: - Editor stacks / split

    /// Side-by-side file editors; tab bar still drives the left pane.
    private var splitEditorArea: some View {
        GeometryReader { geo in
            let fraction = liveSplitFraction ?? CGFloat(splitFraction)
            let clamped = min(max(fraction, 0.2), 0.8)
            let splitterW = EditorHSplitter.width
            let total = max(geo.size.width - splitterW, Self.splitMinPaneWidth * 2)
            let leftW = min(
                max(total * clamped, Self.splitMinPaneWidth),
                total - Self.splitMinPaneWidth
            )

            HStack(spacing: 0) {
                VStack(spacing: 0) {
                    splitPaneHeader(title: workspace.selectedTab?.title ?? "Editor", isSecondary: false)
                    fileEditorStack(visibleTabID: workspace.selectedTabID, paneID: "left")
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
                .frame(width: leftW)

                EditorHSplitter(
                    onDrag: { translationX in
                        let base = splitDragStartFraction ?? CGFloat(splitFraction)
                        if splitDragStartFraction == nil {
                            splitDragStartFraction = CGFloat(splitFraction)
                        }
                        let delta = translationX / max(total, 1)
                        liveSplitFraction = min(max(base + delta, 0.2), 0.8)
                    },
                    onEnd: {
                        if let live = liveSplitFraction {
                            splitFraction = Double(live)
                        }
                        liveSplitFraction = nil
                        splitDragStartFraction = nil
                    }
                )

                VStack(spacing: 0) {
                    splitSecondaryHeader
                    // Mount only the right tab (left stack already keep-alives every tab).
                    if let tab = workspace.splitSecondaryTab {
                        TabEditorPane(
                            tab: tab,
                            fontSize: fontSize,
                            showLineNumbers: showLineNumbers,
                            wrapMode: wrapMode,
                            wrapColumn: wrapColumn,
                            isDebugArmed: forth.isDebugSessionArmed,
                            isDebugPaused: forth.isDebugPaused,
                            breakpointEntries: forth.breakpointEntries,
                            onDebugStepOver: { forth.stepOver() },
                            onDebugStepInto: { forth.stepInto() },
                            onDebugStepOut: { forth.stepOut() },
                            onDebugContinue: { forth.resumeDebug() },
                            onDebugStop: { forth.stopDebug() },
                            onForwardProgramKey: { forth.forwardProgramKey($0) },
                            onPrepareRunLine: { kind, name in forth.prepareRunLine(kind, name: name) },
                            onCommandClickWord: { word in forth.viewWord(word) },
                            onToggleBreakpoint: { word in forth.toggleBreakpoint(word) },
                            isSelectedEditor: false,
                            onEmitCurrent: {
                                ForthMenuSupport.emitCurrentTab(workspace: workspace, forth: forth)
                            },
                            onRunToOffset: { offset in forth.runTo(offset: offset) },
                            onOpenMarkdownLink: { url in
                                openMarkdownLink(url, from: tab.fileURL)
                            }
                        )
                        .id("right-\(tab.id)")
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                    }
                }
                .frame(maxWidth: .infinity)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var splitSecondaryHeader: some View {
        HStack(spacing: 8) {
            Menu {
                ForEach(workspace.tabs) { tab in
                    Button(tab.title) {
                        workspace.setSplitSecondaryTab(id: tab.id)
                    }
                }
            } label: {
                HStack(spacing: 4) {
                    Text(workspace.splitSecondaryTab?.title ?? "Right")
                        .fontWeight(.medium)
                    Image(systemName: "chevron.down")
                        .font(.system(size: 9, weight: .semibold))
                }
            }
            .menuStyle(.borderlessButton)
            .fixedSize()

            Spacer(minLength: 0)

            Button {
                workspace.closeEditorSplit()
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 10, weight: .semibold))
            }
            .buttonStyle(.borderless)
            .help("Close Split")
        }
        .font(.system(size: 11))
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .frame(maxWidth: .infinity)
        .background(Color(nsColor: .controlBackgroundColor))
        .overlay(alignment: .bottom) {
            Rectangle()
                .fill(Color(nsColor: .separatorColor))
                .frame(height: 1)
        }
    }

    /// Docked console, debug bar, and the undocked status strip, under the editor.
    @ViewBuilder
    private func consoleChrome(clampedConsole: CGFloat, maxConsole: CGFloat) -> some View {
        // Keep the docked console mounted while chrome is "hidden" so Show
        // Forth Console can restore the same NSView / transcript.
        let consoleEmbedded = forth.preferDocked && !forth.consoleHidden

        if showForthChrome, consoleEmbedded {
            ConsoleSplitter(
                onDrag: { translationY in
                    let base = dragStartHeight ?? clampedConsole
                    if dragStartHeight == nil { dragStartHeight = clampedConsole }
                    let next = min(
                        max(base - translationY, Self.consoleMinHeight),
                        maxConsole
                    )
                    consoleHeight = next
                },
                onEnd: {
                    dragStartHeight = nil
                    storedConsoleHeight = consoleHeight
                }
            )
        }

        // Debug chrome belongs with the Forth console (below the splitter),
        // replacing the idle status strip — not above the editor/console split.
        if forth.isDebugSessionArmed, showForthChrome {
            DebugToolbar(forth: forth, idleArmWord: { workspace.forthTokenAtCaret() })
        }

        if showForthChrome, consoleEmbedded {
            consolePane
                .frame(height: clampedConsole)
        } else if showForthChrome {
            // Undocked or hidden: status strip only — no empty dock well.
            consolePane
                .fixedSize(horizontal: false, vertical: true)
        } else if consoleEmbedded {
            consolePane
                .frame(height: 0)
                .clipped()
                .opacity(0)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
        }
    }

    /// Center editor stack (empty / search / diff / split / file).
    @ViewBuilder
    private var editorArea: some View {
        // Keep every editor pane mounted so tab switches do not rebuild
        // NSTextView (text was already in memory; tear-down caused the lag).
        if workspace.isEditorEmpty {
            emptyEditorPlaceholder
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else if let search = workspace.selectedSearchTab {
            // Search results use the full editor area (split stays latent).
            SearchResultsView(session: search, workspace: workspace)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else if let diff = workspace.selectedDiffTab {
            // Diff hunks use the full editor area (split stays latent).
            BufferDiskDiffView(session: diff, workspace: workspace)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else if workspace.selectedWebTab != nil {
            // Keep every WebView mounted so tab switches swap the hosted
            // WKWebView instead of leaving the first page on screen.
            ZStack {
                ForEach(workspace.webTabs) { web in
                    let selected = web.id == workspace.selectedTabID
                    WebBrowserView(session: web) {
                        sendWebPageToAskForth(web)
                    }
                    .opacity(selected ? 1 : 0)
                    .allowsHitTesting(selected)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else if workspace.isEditorSplit, workspace.splitSecondaryTab != nil {
            splitEditorArea
        } else {
            fileEditorStack(visibleTabID: workspace.selectedTabID, paneID: "main")
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    /// Append the Web tab URL to the Ask Forth Prompt and show the panel.
    private func sendWebPageToAskForth(_ session: WebSession) {
        let urlText = session.currentURL?.absoluteString
            ?? session.address.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !urlText.isEmpty else { return }
        let existing = aiAssistant.prompt.trimmingCharacters(in: .whitespacesAndNewlines)
        if existing.isEmpty {
            aiAssistant.prompt = urlText
        } else if existing.contains(urlText) {
            // already present
        } else {
            aiAssistant.prompt = existing + "\n" + urlText
        }
        aiAssistant.status = "Added page URL to Prompt."
        showAIAssistant = true
        syncAskForthWindow()
    }

    /// Trailing inspector when docked; floating window when undocked (same model).
    private func syncAskForthWindow() {
        if showAIAssistant, !askForthDocked {
            AskForthWindowController.shared.show(model: aiAssistant, workspace: workspace)
        } else {
            AskForthWindowController.shared.closeQuietly()
        }
    }

    private func splitPaneHeader(title: String, isSecondary: Bool) -> some View {
        HStack(spacing: 8) {
            Text(isSecondary ? "Right" : "Left")
                .foregroundStyle(.secondary)
            Text(title)
                .fontWeight(.medium)
                .lineLimit(1)
            Spacer(minLength: 0)
        }
        .font(.system(size: 11))
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .frame(maxWidth: .infinity)
        .background(Color(nsColor: .controlBackgroundColor))
        .overlay(alignment: .bottom) {
            Rectangle()
                .fill(Color(nsColor: .separatorColor))
                .frame(height: 1)
        }
    }

    /// Preview links. Relative paths open next to the Markdown file.
    /// A `#fragment` stays in the preview. http and https leave the app.
    private func openMarkdownLink(_ url: URL, from fileURL: URL?) {
        if let scheme = url.scheme?.lowercased() {
            if scheme == "file" {
                workspace.openURL(url)
                return
            }
            NSWorkspace.shared.open(url)
            return
        }
        let relative = url.relativePath.isEmpty ? url.relativeString : url.relativePath
        if relative.isEmpty || relative.hasPrefix("#") { return }
        guard let folder = fileURL?.deletingLastPathComponent() else { return }
        let resolved = URL(fileURLWithPath: relative, relativeTo: folder).standardizedFileURL
        workspace.openURL(resolved)
    }

    /// File tabs stay mounted for keep-alive; `visibleTabID` picks which one is interactive.
    /// While split, the right pane’s tab is omitted here so it is not duplicated (hidden
    /// left copies were stealing VIEW-miss find / selection from the right pane).
    private func fileEditorStack(visibleTabID: UUID?, paneID: String) -> some View {
        let secondaryID = workspace.splitSecondaryTabID
        let tabs = workspace.tabs.filter { tab in
            secondaryID == nil || tab.id != secondaryID || tab.id == visibleTabID
        }
        return ZStack {
            ForEach(tabs) { tab in
                let selected = tab.id == visibleTabID
                TabEditorPane(
                    tab: tab,
                    fontSize: fontSize,
                    showLineNumbers: showLineNumbers,
                    wrapMode: wrapMode,
                    wrapColumn: wrapColumn,
                    isDebugArmed: forth.isDebugSessionArmed,
                    isDebugPaused: forth.isDebugPaused,
                    breakpointEntries: forth.breakpointEntries,
                    onDebugStepOver: { forth.stepOver() },
                    onDebugStepInto: { forth.stepInto() },
                    onDebugStepOut: { forth.stepOut() },
                    onDebugContinue: { forth.resumeDebug() },
                    onDebugStop: { forth.stopDebug() },
                    onForwardProgramKey: { forth.forwardProgramKey($0) },
                    onPrepareRunLine: { kind, name in forth.prepareRunLine(kind, name: name) },
                    onCommandClickWord: { word in forth.viewWord(word) },
                    onToggleBreakpoint: { word in forth.toggleBreakpoint(word) },
                    isSelectedEditor: selected,
                    onEmitCurrent: {
                        ForthMenuSupport.emitCurrentTab(workspace: workspace, forth: forth)
                    },
                    onRunToOffset: { offset in forth.runTo(offset: offset) },
                    onOpenMarkdownLink: { url in
                        openMarkdownLink(url, from: tab.fileURL)
                    }
                )
                .opacity(selected ? 1 : 0)
                .allowsHitTesting(selected)
                .accessibilityHidden(!selected)
                // Distinct identity per pane so left/right can both host a tab.
                .id("\(paneID)-\(tab.id)")
            }
        }
    }

    /// Full-width strip above the file list and the editor.
    private var workspaceStatusBar: some View {
        HStack(spacing: 10) {
            Text("EditForth")
                .font(.system(size: 13, weight: .bold))
            Text(EditForthConsoleBanner.marketingVersion)
                .font(.system(size: 13, weight: .semibold))
            if !openFilePath.isEmpty {
                Text(openFilePath)
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .truncationMode(.middle)
                    .help(openFilePath)
            }
            Spacer(minLength: 8)
            Button {
                showAIAssistant.toggle()
            } label: {
                Image(systemName: "sidebar.trailing")
                    .imageScale(.medium)
                    .foregroundStyle(showAIAssistant ? Color.accentColor : Color.secondary)
                    .frame(width: 28, height: 22)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.borderless)
            .help(showAIAssistant ? "Hide Ask Forth (⌥⌘A)" : "Show Ask Forth (⌥⌘A)")
            .accessibilityLabel(showAIAssistant ? "Hide Ask Forth" : "Show Ask Forth")
        }
        .padding(.horizontal, 10)
        .frame(height: 28)
        .frame(maxWidth: .infinity)
        .background(Color(nsColor: .windowBackgroundColor))
        .overlay(alignment: .bottom) {
            Rectangle()
                .fill(Color(nsColor: .separatorColor))
                .frame(height: 1)
        }
    }

    /// Path of the file, diff, or web page in front. Home is shown as `~`.
    private var openFilePath: String {
        let url: URL? = {
            if let file = workspace.selectedTab?.fileURL { return file }
            if let diff = workspace.selectedDiffTab?.fileURL { return diff }
            return workspace.selectedWebTab?.currentURL
        }()
        guard let url else { return "" }
        if url.isFileURL {
            return Self.tildePath(url.path)
        }
        return url.absoluteString
    }

    private static func tildePath(_ path: String) -> String {
        let home = FileManager.default.homeDirectoryForCurrentUser.standardizedFileURL.path
        if path == home { return "~" }
        if path.hasPrefix(home + "/") {
            return "~" + path.dropFirst(home.count)
        }
        return path
    }

    // MARK: - Tab bar

    private var tabBar: some View {
        TabBarScroller(selectedID: workspace.selectedTabID, selectedMidX: selectedTabMidX) {
            HStack(spacing: 0) {
                ForEach(workspace.tabStripItems, id: \.id) { item in
                    TabChip(
                        title: item.title,
                        isSelected: item.id == workspace.selectedTabID,
                        isReadOnly: item.isReadOnly,
                        onSelect: { workspace.selectedTabID = item.id },
                        onClose: { workspace.closeTab(id: item.id) }
                    )
                    .background {
                        if item.id == workspace.selectedTabID {
                            GeometryReader { geo in
                                Color.clear.preference(
                                    key: SelectedTabMidKey.self,
                                    value: geo.frame(in: .named("tabstrip")).midX
                                )
                            }
                        }
                    }
                }
            }
            .fixedSize(horizontal: true, vertical: true)
            .coordinateSpace(name: "tabstrip")
            .onPreferenceChange(SelectedTabMidKey.self) { midX in
                selectedTabMidX = midX
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .fixedSize(horizontal: false, vertical: true)
        .background(Color(nsColor: .windowBackgroundColor))
        .overlay(alignment: .bottom) {
            Rectangle()
                .fill(Color(nsColor: .separatorColor))
                .frame(height: 1)
        }
    }

    private var emptyEditorPlaceholder: some View {
        VStack(spacing: 12) {
            Text("No file open")
                .font(.title3)
                .foregroundStyle(.secondary)
            Text("Create a new file, open a Forth source, or use EDIT / VIEW from 64Forth.")
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
            HStack(spacing: 12) {
                Button("New File") { workspace.newFile() }
                    .keyboardShortcut("n", modifiers: .command)
                Button("Open…") { workspace.openPanel() }
                    .keyboardShortcut("o", modifiers: .command)
            }
        }
        .padding(24)
    }

    // MARK: - Console

    /// Status strip + (when docked) companion console. Undocked/hidden: strip only.
    private var consolePane: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 8) {
                Text(forth.isConnected ? "Engine connected" : "Engine down")
                if forth.isDebugSessionArmed {
                    Text("· debugging")
                        .foregroundStyle(.orange)
                    Text("F6 over · F7 into · view mode: Space/i")
                        .foregroundStyle(.secondary)
                }
                if !forth.isDebugSessionArmed {
                Button("INCLUDE") {
                    ForthMenuSupport.includeCurrentTab(workspace: workspace, forth: forth)
                }
                .disabled(!forth.isConnected || forth.isDebugSessionArmed || workspace.selectedTab == nil)
                .help("INCLUDE current tab (F4) — save if needed, ANEW <file>_MODULE, then INCLUDED. A clean Untitled picks a file, opens it, then INCLUDEs it.")
                .controlSize(.small)
                Button("RUN") {
                    forth.prepareRunLine(
                        ForthConnectionManager.runLineKindFromCurrentModifiers(),
                        name: workspace.forthHighlightedWord()
                    )
                }
                .disabled(!forth.isConnected || forth.isDebugSessionArmed)
                .help("RUN (F5) — highlighted word, else the last definition in the file just included. Return to run. ⌘F5 = DEBUG; ⌘⇧F5 = BPGO")
                .controlSize(.small)
                Button("EMIT") {
                    ForthMenuSupport.emitCurrentTab(workspace: workspace, forth: forth)
                }
                .disabled(!forth.isConnected || forth.isDebugSessionArmed || workspace.selectedTab == nil)
                .help("Emit Window App — INCLUDE then EMIT-AUTO (LAST). Default: WINDOW + Press a key to exit. See EMIT-NO-PAUSE / EMIT-NO-WINDOW / EMIT-NO-WRAPPER")
                .controlSize(.small)
                }
                Button("Pause") {
                    forth.breakAsap()
                    EditorFocus.request()
                }
                .disabled(!forth.isConnected)
                .help("Break Now — next ITC instruction at/above DEBUGGER-END (⌃⌘Y). Not inside CODE or a blocked KEY.")
                .controlSize(.small)
                .keyboardShortcut("y", modifiers: [.control, .command])
                Button("Restart") {
                    forth.restartCompanion()
                }
                .help("Restart Forth — fresh image. The editor, file list, and open tabs stay.")
                .controlSize(.small)
                Spacer()
                BreakpointsPanelButton(forth: forth, idleArmWord: { workspace.forthTokenAtCaret() })
                if forth.isConnected {
                    if forth.preferDocked {
                        Button("Undock") { forth.undockForth() }
                    } else if forth.consoleHidden {
                        Button("Unhide Forth") { forth.unhideForthConsole() }
                    } else {
                        Button("Dock") { forth.dockForth() }
                    }
                } else {
                    Button("Start Forth") { forth.ping() }
                }
            }
            .font(.system(size: 12, design: .monospaced))
            .padding(.horizontal, 8)
            .padding(.vertical, 6)

            if let note = forth.statusNote {
                Text(note)
                    .font(.system(size: 12, design: .monospaced))
                    .foregroundStyle(note.contains("failed") ? Color.red : Color.secondary)
                    .lineLimit(1)
                    .truncationMode(.tail)
                    .padding(.horizontal, 8)
                    .padding(.bottom, 4)
            }

            if let err = forth.lastError {
                Text(err)
                    .font(.system(size: 12, design: .monospaced))
                    .foregroundStyle(.red)
                    .padding(.horizontal, 8)
                    .padding(.bottom, 4)
            }

            if forth.preferDocked, !forth.consoleHidden {
                // Bottom edge of the Ping/status strip — darker/thicker than a hairline.
                Rectangle()
                    .fill(Color(nsColor: .labelColor).opacity(0.70))
                    .frame(height: 1)
                    .frame(maxWidth: .infinity)

                // Only one DockedConsoleView may drain emit — floating window owns it when undocked.
                DockedConsoleView(forth: forth)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .frame(
            maxWidth: .infinity,
            maxHeight: (forth.preferDocked && !forth.consoleHidden) ? .infinity : nil,
            alignment: .topLeading
        )
        .background(Color(nsColor: .controlBackgroundColor))
    }

    private func installGotoObserver() {
        guard gotoObserver == nil else { return }
        gotoObserver = DistributedNotificationCenter.default().addObserver(
            forName: PendingGoto.notificationName,
            object: nil,
            queue: .main
        ) { _ in
            workspace.handlePendingGoto()
        }
    }
}

// MARK: - Tab UI

private struct SelectedTabMidKey: PreferenceKey {
    static var defaultValue: CGFloat = -1
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) {
        let next = nextValue()
        if next >= 0 { value = next }
    }
}

/// Horizontal tab strip. A classic scrollbar appears under the names when they
/// do not fit, and hides again when they do.
private struct TabBarScroller<Content: View>: NSViewRepresentable {
    var selectedID: UUID?
    var selectedMidX: CGFloat
    var content: Content

    init(selectedID: UUID?, selectedMidX: CGFloat, @ViewBuilder content: () -> Content) {
        self.selectedID = selectedID
        self.selectedMidX = selectedMidX
        self.content = content()
    }

    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeNSView(context: Context) -> TabBarScrollView {
        let scroll = TabBarScrollView()
        scroll.drawsBackground = false
        scroll.backgroundColor = .clear
        scroll.borderType = .noBorder
        scroll.hasVerticalScroller = false
        scroll.hasHorizontalScroller = true
        scroll.autohidesScrollers = true
        scroll.scrollerStyle = .legacy
        scroll.horizontalScrollElasticity = .automatic
        scroll.verticalScrollElasticity = .none
        scroll.usesPredominantAxisScrolling = true
        scroll.setContentHuggingPriority(.required, for: .vertical)
        scroll.setContentCompressionResistancePriority(.required, for: .vertical)
        let clip = TabBarClipView()
        clip.drawsBackground = false
        scroll.contentView = clip
        let host = NSHostingView(rootView: content)
        host.sizingOptions = .intrinsicContentSize
        host.translatesAutoresizingMaskIntoConstraints = true
        scroll.documentView = host
        return scroll
    }

    func updateNSView(_ scroll: TabBarScrollView, context: Context) {
        guard let host = scroll.documentView as? NSHostingView<Content> else { return }
        host.rootView = content
        scroll.relayoutHost()
        let coordinator = context.coordinator
        guard coordinator.scrolledID != selectedID else { return }
        if coordinator.pendingID != selectedID {
            coordinator.pendingID = selectedID
            coordinator.midAtChange = selectedMidX
            return
        }
        guard selectedMidX >= 0, selectedMidX != coordinator.midAtChange else { return }
        coordinator.scrolledID = selectedID
        let rect = NSRect(x: selectedMidX - 24, y: 0, width: 48, height: 1)
        let visible = scroll.contentView.bounds
        if rect.minX < visible.minX || rect.maxX > visible.maxX {
            scroll.contentView.scrollToVisible(rect)
        }
    }

    final class Coordinator {
        var scrolledID: UUID?
        var pendingID: UUID?
        var midAtChange: CGFloat = -1
    }
}

private final class TabBarClipView: NSClipView {
    override var isFlipped: Bool { true }
}

private final class TabBarScrollView: NSScrollView {
    private var lastIntrinsicHeight: CGFloat = 28
    private var layingOut = false

    override var intrinsicContentSize: NSSize {
        NSSize(width: NSView.noIntrinsicMetric, height: lastIntrinsicHeight)
    }

    func relayoutHost() {
        guard !layingOut, let host = documentView else { return }
        layingOut = true
        defer { layingOut = false }
        host.layoutSubtreeIfNeeded()
        let fit = host.fittingSize
        let clipW = bounds.width > 1 ? contentView.bounds.width : 0
        let contentW = max(fit.width, 1)
        // One row of tabs. A bad fitting height during a panel resize must not stick.
        let chipH: CGFloat = (fit.height >= 20 && fit.height <= 36) ? fit.height : 28
        let overflow = clipW > 1 && contentW > clipW + 1
        let scrollerH: CGFloat = overflow ? min(max(horizontalScroller?.fittingSize.height ?? 0, 14), 16) : 0
        host.frame = NSRect(x: 0, y: 0, width: contentW, height: chipH)
        let next = chipH + scrollerH
        if abs(next - lastIntrinsicHeight) > 0.5 {
            lastIntrinsicHeight = next
            invalidateIntrinsicContentSize()
        }
        reflectScrolledClipView(contentView)
    }

    override func layout() {
        super.layout()
        relayoutHost()
    }
}

private struct TabChip: View {
    var title: String
    var isSelected: Bool
    var isReadOnly: Bool
    var onSelect: () -> Void
    var onClose: () -> Void

    /// Selected editable file. Pale enough to read black text on the white window.
    private static let selectedGreen = Color(red: 0.84, green: 0.94, blue: 0.84)
    /// Selected read-only file. Same fill as the View mode bar.
    private static let selectedYellow = Color.yellow.opacity(0.22)

    var body: some View {
        HStack(spacing: 6) {
            Button(action: onSelect) {
                Text(title)
                    .lineLimit(1)
            }
            .buttonStyle(.plain)

            Button(action: onClose) {
                Image(systemName: "xmark")
                    .font(.system(size: 9, weight: .bold))
                    .foregroundStyle(.secondary)
            }
            .buttonStyle(.plain)
            .help("Close tab")
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 5)
        .background(isSelected ? (isReadOnly ? Self.selectedYellow : Self.selectedGreen) : Color.clear)
        .overlay(alignment: .bottom) {
            Rectangle()
                .fill(isSelected ? Color.accentColor : Color.clear)
                .frame(height: 2)
        }
        .contentShape(Rectangle())
        .onTapGesture(perform: onSelect)
    }
}

/// Editor + view-mode banner for one tab (ObservedObject so text edits refresh dirty title).
private struct TabEditorPane: View {
    @ObservedObject var tab: EditorTab
    var fontSize: Double
    var showLineNumbers: Bool
    var wrapMode: String
    var wrapColumn: Int
    var isDebugArmed: Bool
    var isDebugPaused: Bool
    var breakpointEntries: [BreakpointEntry]
    var onDebugStepOver: () -> Void
    var onDebugStepInto: () -> Void
    var onDebugStepOut: () -> Void
    var onDebugContinue: () -> Void
    var onDebugStop: () -> Void
    var onForwardProgramKey: (Int32) -> Void
    var onPrepareRunLine: (ForthConnectionManager.RunLineKind, String?) -> Void
    var onCommandClickWord: (String) -> Void
    var onToggleBreakpoint: (String) -> Void
    var isSelectedEditor: Bool
    var onEmitCurrent: () -> Void
    var onRunToOffset: (Int) -> Void
    var onOpenMarkdownLink: (URL) -> Void = { _ in }

    /// Formatted preview is display-only. Source keeps the plain-text editor.
    private var showsMarkdownPreview: Bool {
        tab.isMarkdownFile && !tab.showsMarkdownSource
    }

    var body: some View {
        VStack(spacing: 0) {
            if tab.isMarkdownFile {
                markdownDisplayBar
            }
            if tab.isViewMode && !showsMarkdownPreview {
                HStack(spacing: 8) {
                    Text("View mode")
                        .fontWeight(.semibold)
                    Text(
                        isDebugArmed
                            ? (isDebugPaused
                                ? "Read-only — F5–F8 / i o Space g q drive the stepper"
                                : "Running — Space and Return go to the program")
                            : "Read-only — typing asks to switch to Edit"
                    )
                        .foregroundStyle(.secondary)
                    Spacer()
                    Button("Edit") {
                        tab.isViewMode = false
                    }
                    .keyboardShortcut("e", modifiers: [.command, .shift])
                }
                .font(.system(size: 11))
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .frame(maxWidth: .infinity)
                .background(Color.yellow.opacity(0.22))
            }

            if showsMarkdownPreview {
                MarkdownPreviewView(
                    markdown: tab.text,
                    bodyPointSize: fontSize,
                    onLink: onOpenMarkdownLink
                )
            } else {
                EditorTextView(
                    text: Binding(
                        get: { tab.text },
                        set: { newValue in
                            if tab.text != newValue {
                                tab.text = newValue
                                tab.isDirty = true
                                EditorCaretNotice.post(tab: tab.id)
                            }
                        }
                    ),
                    fontSize: fontSize,
                    gotoLine: $tab.gotoLine,
                    highlightName: $tab.highlightName,
                    highlightOff: $tab.highlightOff,
                    highlightLen: $tab.highlightLen,
                    highlightEpoch: tab.highlightEpoch,
                    isViewMode: $tab.isViewMode,
                    selection: Binding(
                        get: { tab.selection },
                        set: { newValue in
                            guard tab.selection != newValue else { return }
                            tab.selection = newValue
                            EditorCaretNotice.post(tab: tab.id)
                        }
                    ),
                    topVisibleLine: Binding(
                        get: { tab.topVisibleLine },
                        set: { tab.topVisibleLine = $0 }
                    ),
                    isDebugArmed: isDebugArmed,
                    isDebugPaused: isDebugPaused,
                    showLineNumbers: showLineNumbers,
                    wrapMode: wrapMode,
                    wrapColumn: wrapColumn,
                    breakpointEntries: breakpointEntries,
                    onDebugStepOver: onDebugStepOver,
                    onDebugStepInto: onDebugStepInto,
                    onDebugStepOut: onDebugStepOut,
                    onDebugContinue: onDebugContinue,
                    onDebugStop: onDebugStop,
                    onForwardProgramKey: onForwardProgramKey,
                    onPrepareRunLine: onPrepareRunLine,
                    onCommandClickWord: onCommandClickWord,
                    onToggleBreakpoint: onToggleBreakpoint,
                    isSelectedEditor: isSelectedEditor,
                    onEmitCurrent: onEmitCurrent,
                    onRunToOffset: onRunToOffset
                )
            }
        }
    }

    /// Preview is read-only. Source is the existing text editor, including view mode.
    private var markdownDisplayBar: some View {
        HStack(spacing: 8) {
            Picker("Markdown", selection: Binding(
                get: { tab.showsMarkdownSource },
                set: { tab.showsMarkdownSource = $0 }
            )) {
                Text("Preview").tag(false as Bool)
                Text("Source").tag(true as Bool)
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .controlSize(.small)
            .frame(width: 170)
            .help("Preview shows formatted Markdown. Source is the plain-text editor.")
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .frame(maxWidth: .infinity)
        .background(Color(nsColor: .controlBackgroundColor))
        .overlay(alignment: .bottom) {
            Rectangle()
                .fill(Color(nsColor: .separatorColor))
                .frame(height: 1)
        }
    }
}

/// Popover button: click toggles BREAK under the editor caret (same as F9 / ⌘\)
/// and opens the list to enable/disable/delete / Arm.
private struct BreakpointsPanelButton: View {
    @ObservedObject var forth: ForthConnectionManager
    var idleArmWord: (() -> String?)? = nil
    @State private var isPresented = false

    var body: some View {
        Button {
            // Same path as F9 / ⌘\ / Debug → Toggle Breakpoint.
            NotificationCenter.default.post(
                name: .sixtyFourEditToggleBreakpoint,
                object: nil
            )
            isPresented = true
        } label: {
            HStack(spacing: 4) {
                Image(systemName: "breakpoint")
                Text(buttonTitle)
            }
        }
        .help("Toggle BREAK on the word under the editor caret (F9 / ⌘\\), then show the list")
        .popover(isPresented: $isPresented, arrowEdge: .bottom) {
            BreakpointsPanel(forth: forth, idleArmWord: idleArmWord)
                .frame(minWidth: 300, idealWidth: 340, minHeight: 240, idealHeight: 300, maxHeight: 480)
                .padding(12)
        }
    }

    private var buttonTitle: String {
        let n = forth.breakpointEntries.count
        return n == 0 ? "Breakpoints" : "Breakpoints (\(n))"
    }
}

/// Shared BREAK table UI for the console header and Debug toolbar.
private struct BreakpointsPanel: View {
    @ObservedObject var forth: ForthConnectionManager
    var idleArmWord: (() -> String?)? = nil

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("Breakpoints")
                    .font(.headline)
                Spacer()
                Button("Toggle caret") {
                    NotificationCenter.default.post(
                        name: .sixtyFourEditToggleBreakpoint,
                        object: nil
                    )
                }
                .disabled(!forth.isConnected)
                .help("Toggle BREAK on the word under the editor caret (F9 / ⌘\\)")
                .controlSize(.small)
                Button("Arm") {
                    forth.armBreakGo(runWord: idleArmWord?())
                    EditorFocus.request()
                }
                .disabled(!forth.isConnected)
                .help(
                    forth.isDebugSessionArmed
                        ? "Continue until an enabled BREAK hits"
                        : "Idle: BPGO the caret word, else the first enabled breakpoint"
                )
                .controlSize(.small)
            }

            if forth.breakpointEntries.isEmpty {
                Text("None yet — click Breakpoints / F9 / ⌘\\ on a word in the editor.")
                    .foregroundStyle(.secondary)
                    .font(.system(size: 11))
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
            } else {
                ScrollView {
                    VStack(alignment: .leading, spacing: 4) {
                        ForEach(forth.breakpointEntries, id: \.name) { entry in
                            BreakpointRow(forth: forth, entry: entry)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .frame(minHeight: 88, maxHeight: 280)
            }

            VStack(alignment: .leading, spacing: 4) {
                Text("F9 / ⌘\\ / this button toggles BREAK under the editor caret.")
                Text(
                    forth.isDebugSessionArmed
                        ? "Arm continues until an enabled BREAK hits."
                        : "Idle: ⌘⇧F5 or BPGO <word> runs until a break."
                )
            }
            .font(.system(size: 10))
            .foregroundStyle(.secondary)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .font(.system(size: 12, design: .monospaced))
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }
}

private struct BreakpointRow: View {
    @ObservedObject var forth: ForthConnectionManager
    var entry: BreakpointEntry

    var body: some View {
        HStack(spacing: 8) {
            Toggle(
                "",
                isOn: Binding(
                    get: { entry.enabled },
                    set: { forth.setBreakpointEnabled(entry.name, enabled: $0) }
                )
            )
            .toggleStyle(.checkbox)
            .help(entry.enabled ? "Disable (keep slot)" : "Enable")
            Text(entry.name)
                .foregroundStyle(entry.enabled ? Color.primary : Color.secondary)
                .lineLimit(1)
            Spacer(minLength: 4)
            Button {
                forth.removeBreakpoint(entry.name)
            } label: {
                Image(systemName: "trash")
            }
            .buttonStyle(.borderless)
            .foregroundStyle(.red)
            .help("Delete breakpoint")
            .controlSize(.small)
        }
        .padding(.vertical, 2)
    }
}

/// Shown while 64Forth ITC DEBUG / TDBG is armed; hidden otherwise.
///
/// F5–F8 / ⌘⇧Y are wired here so they still work when focus is in the console
/// field. Bare letters stay off the toolbar so they never steal edit-mode typing;
/// view-mode letter mapping lives in `EditorTextView` only while armed.
private struct DebugToolbar: View {
    @ObservedObject var forth: ForthConnectionManager
    var idleArmWord: (() -> String?)? = nil

    private var barColor: Color {
        forth.isConnected
            ? Color.green.opacity(0.18)
            : Color.orange.opacity(0.18)
    }

    private var accent: Color {
        forth.isConnected ? .green : .orange
    }

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: "ladybug.fill")
                .foregroundStyle(accent)
            Text("Debug")
                .fontWeight(.semibold)
            BreakpointsPanelButton(forth: forth)
            Button("Arm") {
                forth.armBreakGo(runWord: idleArmWord?())
                EditorFocus.request()
            }
            .help(forth.isDebugSessionArmed
                  ? "Continue until an enabled BREAK hits"
                  : "Idle: BPGO caret word, else the first enabled breakpoint")
            Button("Pause") {
                forth.breakAsap()
                EditorFocus.request()
            }
            .help("Break Now — interrupt Continue/BPGO/Run-to at the next allowed token (⌃⌘Y)")
            Spacer(minLength: 8)
            Button("Step Over") { forth.stepOver() }
                .keyboardShortcut(Self.f6)
                .help("Step Over (F6)")
            Button("Step Into") { forth.stepInto() }
                .keyboardShortcut(Self.f7)
                .help("Step Into (F7)")
            Button("Step Out") { forth.stepOut() }
                .keyboardShortcut(Self.f8)
                .help("Step Out (F8)")
            Button("Continue") { forth.resumeDebug() }
                .keyboardShortcut(Self.f5)
                .help("Continue (F5 or ⌘⇧Y)")
            // Second Continue binding (Forth console uses ⌘⇧Y / g).
            Button("") { forth.resumeDebug() }
                .keyboardShortcut("y", modifiers: [.command, .shift])
                .frame(width: 0, height: 0)
                .opacity(0)
                .accessibilityHidden(true)
            Button("Stop") { forth.stopDebug() }
                .keyboardShortcut(.escape)
                .foregroundStyle(.red)
                .help("Stop (Esc)")
        }
        .font(.system(size: 11))
        .buttonStyle(.bordered)
        .controlSize(.small)
        .padding(.horizontal, 10)
        .padding(.vertical, 5)
        .frame(maxWidth: .infinity)
        .background(barColor)
        .contentShape(Rectangle())
        .onTapGesture { EditorFocus.request() }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Debug toolbar")
        .help("Breakpoints · Arm · F6 over · F7 into · F8 out · F5/⌘⇧Y continue · Esc stop")
    }

    private static let f5 = KeyEquivalent(Character(UnicodeScalar(NSF5FunctionKey)!))
    private static let f6 = KeyEquivalent(Character(UnicodeScalar(NSF6FunctionKey)!))
    private static let f7 = KeyEquivalent(Character(UnicodeScalar(NSF7FunctionKey)!))
    private static let f8 = KeyEquivalent(Character(UnicodeScalar(NSF8FunctionKey)!))
}

/// Vertical drag handle between side-by-side panes.
private struct EditorHSplitter: View {
    static let width: CGFloat = 8

    var label: String = "Resize editor split"
    var onDrag: (CGFloat) -> Void
    var onEnd: () -> Void

    var body: some View {
        ZStack {
            Rectangle()
                .fill(Color(nsColor: .separatorColor).opacity(0.55))
            Rectangle()
                .fill(Color(nsColor: .separatorColor))
                .frame(width: 2)
            Rectangle()
                .fill(Color.clear)
                .contentShape(Rectangle())
                .onHover { inside in
                    if inside {
                        NSCursor.resizeLeftRight.push()
                    } else {
                        NSCursor.pop()
                    }
                }
                .gesture(
                    DragGesture(minimumDistance: 1, coordinateSpace: .global)
                        .onChanged { value in
                            onDrag(value.translation.width)
                        }
                        .onEnded { _ in
                            onEnd()
                        }
                )
        }
        .frame(width: Self.width)
        .frame(maxHeight: .infinity)
        .accessibilityLabel(label)
        .accessibilityAddTraits(.isButton)
    }
}

/// Drag handle between editor and console; drag up to grow the console.
private struct ConsoleSplitter: View {
    /// Hit target ~3× the old 6pt bar so it is easier to grab.
    static let height: CGFloat = 18

    var onDrag: (CGFloat) -> Void
    var onEnd: () -> Void

    var body: some View {
        ZStack {
            // Soft fill across the whole grab strip.
            Rectangle()
                .fill(Color(nsColor: .separatorColor).opacity(0.60))
            // Bold center rule (~3× the old 1pt hairline).
            Rectangle()
                .fill(Color(nsColor: .separatorColor))
                .frame(height: 3)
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
                    // Global space: the splitter moves in the VStack as console
                    // height changes; local translation then oscillates (~splitter
                    // height) and the pane flashes between two sizes.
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
        .accessibilityLabel("Resize console")
        .accessibilityAddTraits(.isButton)
    }
}

/// Keep the window title at EditForth. `representedURL` is the open file for
/// proxy-icon and pending-goto, and does not rename the window.
private struct WindowChrome: NSViewRepresentable {
    var url: URL?

    func makeNSView(context: Context) -> NSView {
        let view = NSView()
        DispatchQueue.main.async { apply(from: view) }
        return view
    }

    func updateNSView(_ nsView: NSView, context: Context) {
        DispatchQueue.main.async { apply(from: nsView) }
    }

    private func apply(from view: NSView) {
        guard let window = view.window else { return }
        let id = AppDelegate.workspaceWindowID
        // If another workspace window is already tagged, this scene is a Finder-open
        // duplicate — close it so only one EditForth window remains.
        let others = NSApp.windows.filter {
            $0.identifier == id && $0 !== window && ($0.isVisible || $0.isKeyWindow)
        }
        if !others.isEmpty {
            DispatchQueue.main.async {
                window.close()
            }
            return
        }
        window.identifier = id
        window.representedURL = url
        window.title = "EditForth"
    }
}

#Preview {
    ContentView()
        .environmentObject(WorkspaceModel())
        .environmentObject(ForthConnectionManager())
}
