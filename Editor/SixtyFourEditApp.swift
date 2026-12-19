//
//  SixtyFourEditApp.swift
//  64Edit
//
//  Created by Tom Zimmer on 9/29/26.
//

import SwiftUI

/// Editor UI. Process entry is `EditForthMain`, so `--companion` and `--agent`
/// run this same executable without opening the workspace window.
struct SixtyFourEditApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @StateObject private var workspace = WorkspaceModel()
    @StateObject private var forth = ForthConnectionManager()
    @State private var updates = AppUpdateController()
    @AppStorage("showForthChrome") private var showForthChrome = true
    @AppStorage("showLineNumbers") private var showLineNumbers = true
    /// View → Ask Forth — local Ollama assistant inspector.
    @AppStorage("showAIAssistant") private var showAIAssistant = false
    /// `off` | `window` | `column` — View → Wrap at Column.
    @AppStorage("editorWrapMode") private var wrapMode = "off"
    /// Preset / Other… value when `wrapMode == "column"`.
    @AppStorage("editorWrapColumn") private var wrapColumn = 100
    /// EditForth menu. Missing means checked. Check for Updates still runs when this is off.
    @AppStorage(AppUpdatePreference.automaticKey) private var automaticallyCheckForUpdates = true

    private static let wrapColumnPresets = [60, 80, 100]

    /// Label shown beside **Wrap at Column** (Off / Window / 60 / custom Other).
    private var wrapAtColumnLabel: String {
        switch wrapMode {
        case "window":
            return "Window"
        case "column":
            return "\(wrapColumn)"
        default:
            return "Off"
        }
    }

    /// True when the column is a custom Other… value (not 60/80/100).
    private var isOtherWrapColumn: Bool {
        wrapMode == "column" && !Self.wrapColumnPresets.contains(wrapColumn)
    }

    init() {
        NotificationCenter.default.addObserver(
            forName: NSApplication.didBecomeActiveNotification,
            object: nil,
            queue: .main
        ) { _ in
            FileMenuFixup.install()
        }
    }

    var body: some Scene {
        // WindowGroup (not DocumentGroup): cold-launch from Finder / `open file.fth`
        // must always create the workspace window. A lone `Window(id:)` can leave
        // the process running with no UI when Launch Services opens a document.
        //
        // handlesExternalEvents(matching: ["*"]) — an *existing* scene claims Finder /
        // `open file.fth` events so SwiftUI does not create a second WindowGroup window.
        // (Empty matching does the opposite: no scene claims the event → new window.)
        // AppDelegate.application(_:open:) still opens a tab in the shared workspace.
        WindowGroup("EditForth") {
            ContentView()
                .environmentObject(workspace)
                .environmentObject(forth)
                .frame(minWidth: 640, minHeight: 420)
                // Prefer this scene for external file opens (pairs with scene matching "*").
                .handlesExternalEvents(preferring: ["*"], allowing: ["*"])
                .onOpenURL { url in
                    workspace.openExternalURLs([url])
                    appDelegate.collapseExtraWorkspaceWindowsSoon()
                }
                .onAppear {
                    appDelegate.attach(workspace: workspace, forth: forth)
                    // ContentView owns connect/launch from Show Forth Console visibility.
                    updates.checkOnLaunch()
                }
                .sheet(
                    isPresented: Binding(
                        get: { updates.showsPanel },
                        set: { presented in
                            if presented {
                                updates.showsPanel = true
                            } else if !updates.quittingForInstall {
                                updates.dismiss()
                            }
                        }
                    ),
                    onDismiss: { updates.quitAfterUpdateSheet() }
                ) {
                    AppUpdatePanel(updates: updates)
                }
        }
        .handlesExternalEvents(matching: ["*"])
        .defaultSize(width: 960, height: 700)
        .commands {
            CommandGroup(after: .appInfo) {
                Button("Check for Updates…") { updates.checkFromMenu() }
                    .accessibilityIdentifier("Check for Updates")
                Toggle("Automatically Check for Updates", isOn: $automaticallyCheckForUpdates)
                    .accessibilityIdentifier("Automatically Check for Updates")
            }
            CommandGroup(replacing: .newItem) {
                Button("New File") {
                    workspace.newFile()
                }
                .keyboardShortcut("n", modifiers: .command)

                Button("Open…") {
                    workspace.openPanel()
                }
                .keyboardShortcut("o", modifiers: .command)
            }
            CommandGroup(replacing: .saveItem) {
                Button("Save") {
                    _ = workspace.saveSelected()
                }
                .keyboardShortcut("s", modifiers: .command)

                Button("Save As…") {
                    _ = workspace.saveSelectedAs()
                }
                .keyboardShortcut("s", modifiers: [.command, .shift])

                Button("Compare with Disk") {
                    _ = workspace.compareSelectedWithDisk()
                }
                .disabled(!workspace.canCompareSelectedWithDisk)

                Button("Close Tab") {
                    // Last tab → empty placeholder (New File / Open…), not auto-Untitled.
                    workspace.closeSelected()
                }
                .keyboardShortcut("w", modifiers: .command)
            }
            // TextEdit-style find/replace bar on the focused editor / console NSTextView.
            // (SwiftUI Edit→Find alone often misses embedded AppKit text views.)
            CommandGroup(after: .pasteboard) {
                Divider()
                Button("Find…") {
                    FindSupport.perform(.showFindInterface)
                }
                .keyboardShortcut("f", modifiers: .command)
                Button("Find and Replace…") {
                    FindSupport.perform(.showReplaceInterface)
                }
                .keyboardShortcut("f", modifiers: [.command, .shift])
                Button("Find Next") {
                    FindSupport.perform(.nextMatch)
                }
                .keyboardShortcut("g", modifiers: .command)
                Button("Find Previous") {
                    FindSupport.perform(.previousMatch)
                }
                .keyboardShortcut("g", modifiers: [.command, .shift])
                Button("Use Selection for Find") {
                    FindSupport.perform(.setSearchString)
                }
                // No ⌘E — that stays free for future VIEW-under-caret; use the menu.
                Divider()
                Button("Replace") {
                    FindSupport.perform(.replace)
                }
                Button("Replace and Find Next") {
                    FindSupport.perform(.replaceAndFind)
                }
                Button("Replace All") {
                    FindSupport.perform(.replaceAll)
                }
                Divider()
                Button("Toggle Line Comment") {
                    NotificationCenter.default.post(name: .sixtyFourEditToggleLineComment, object: nil)
                }
                .keyboardShortcut("/", modifiers: .command)
                .disabled(workspace.selectedTab == nil || workspace.selectedTab?.isViewMode == true)
                .help("Add or remove a leading backslash and space on each selected line. A caret with no selection toggles that line.")
                Divider()
                Button("Search in Folders…") {
                    SearchFoldersPanel.run(workspace: workspace)
                }
                .keyboardShortcut("f", modifiers: [.command, .option])
            }
            // Merge into the system View menu (CommandMenu("View") creates a second one).
            CommandGroup(after: .toolbar) {
                Button(workspace.selectedTab?.isViewMode == true ? "Allow Editing" : "Browse Mode") {
                    workspace.toggleBrowseMode()
                }
                .keyboardShortcut("b", modifiers: [.command, .shift])
                .disabled(workspace.selectedTab == nil) // search/diff tabs are not browse/edit

                Divider()

                Toggle("Show Forth Console", isOn: $showForthChrome)
                Toggle("Show Line Numbers", isOn: $showLineNumbers)
                Toggle(showAIAssistant ? "Hide Ask Forth" : "Show Ask Forth", isOn: $showAIAssistant)
                    .keyboardShortcut("a", modifiers: [.command, .option])

                Button("Open Web Page") {
                    workspace.openWebPage()
                }
                .keyboardShortcut("l", modifiers: [.command, .shift])
                .help("Open an embedded browser tab (forth-standard.org). Type a URL or search in the address field.")

                Button("Open GitHub in Safari") {
                    ForthMenuSupport.openGitHubInSafari()
                }
                .help("Open https://github.com/Win32Forth/EditForth in Safari.")

                Divider()

                Button(workspace.isEditorSplit ? "Close Split" : "Split Editor") {
                    if workspace.isEditorSplit {
                        workspace.closeEditorSplit()
                    } else {
                        workspace.openEditorSplit()
                    }
                }
                .disabled(workspace.tabs.isEmpty)

                Divider()

                Menu("Wrap at Column\t\(wrapAtColumnLabel)") {
                    Button("\(wrapMode == "off" ? "✓ " : "   ")Off") {
                        wrapMode = "off"
                    }
                    Button("\(wrapMode == "window" ? "✓ " : "   ")Window") {
                        wrapMode = "window"
                    }
                    ForEach(Self.wrapColumnPresets, id: \.self) { col in
                        let selected = wrapMode == "column" && wrapColumn == col
                        Button("\(selected ? "✓ " : "   ")\(col)") {
                            wrapColumn = col
                            wrapMode = "column"
                        }
                    }
                    Button("\(isOtherWrapColumn ? "✓ " : "   ")Other…") {
                        promptWrapColumn()
                    }
                }
            }
            CommandMenu("Format") {
                Button("Bigger") {
                    bumpFont(1)
                }
                .keyboardShortcut("+", modifiers: .command)

                Button("Smaller") {
                    bumpFont(-1)
                }
                .keyboardShortcut("-", modifiers: .command)

                Button("Reset Size (13)") {
                    UserDefaults.standard.set(13.0, forKey: "editorFontSize")
                }
            }
            // ⌘\ stays Toggle Breakpoint (not Wrap Lines).
            CommandMenu("Debug") {
                Button("Toggle Breakpoint") {
                    NotificationCenter.default.post(
                        name: .sixtyFourEditToggleBreakpoint,
                        object: nil
                    )
                }
                .keyboardShortcut("\\", modifiers: [.command])

                Button("Break Now") {
                    forth.breakAsap()
                }
                .keyboardShortcut("y", modifiers: [.control, .command])
                .disabled(!forth.isConnected)
                .help("Pause at the next Forth instruction above DEBUGGER-END")
            }

            // Forth actions must live here: the console window is EditForth-owned, so the
            // companion process menu bar never becomes active while you use the REPL.
            CommandMenu("Forth") {
                // F4 / F5 family are handled in DebugKeyMonitor (bare function-key
                // menu shortcuts are unreliable in SwiftUI). Titles show the keys.
                Button("INCLUDE Current (F4)") {
                    ForthMenuSupport.includeCurrentTab(workspace: workspace, forth: forth)
                }
                .disabled(!forth.isConnected || forth.isDebugSessionArmed)

                Button("RUN (F5)") {
                    forth.prepareRunLine(.execute, name: workspace.forthHighlightedWord())
                }
                .disabled(!forth.isConnected || forth.isDebugSessionArmed)
                .help("Type the highlighted word, or the last definition in the file just included, on the console. Return runs it.")

                Button("DEBUG (⌘F5)") {
                    forth.prepareRunLine(.debug, name: workspace.forthHighlightedWord())
                }
                .disabled(!forth.isConnected || forth.isDebugSessionArmed)

                Button("BPGO (⌘⇧F5)") {
                    forth.prepareRunLine(.bpgo, name: workspace.forthHighlightedWord())
                }
                .disabled(!forth.isConnected || forth.isDebugSessionArmed)

                Button("EMIT Current") {
                    ForthMenuSupport.emitCurrentTab(workspace: workspace, forth: forth)
                }
                .disabled(!forth.isConnected || forth.isDebugSessionArmed)

                Button("FLOAD…") {
                    ForthMenuSupport.presentFload(forth: forth)
                }
                .keyboardShortcut("l", modifiers: [.command, .shift])
                .disabled(!forth.isConnected)

                Button("CHDIR…") {
                    ForthMenuSupport.presentChdir(forth: forth)
                }
                .keyboardShortcut("d", modifiers: [.command, .shift])
                .disabled(!forth.isConnected)

                Button("Open File…") {
                    ForthMenuSupport.presentEdit(workspace: workspace, forth: forth)
                }

                Divider()

                Button("CLS") {
                    ForthMenuSupport.clearConsole(forth: forth)
                }
                .keyboardShortcut("k", modifiers: [.command])
                .disabled(!forth.isConnected)

                Divider()

                Button("Update User Data in EditForth Folder") {
                    ForthMenuSupport.updateUserData(forth: forth)
                }
                .disabled(!forth.isConnected)

                Button("Restore Shipped Files to EditForth Folder") {
                    ForthMenuSupport.restoreShippedFiles(forth: forth)
                }
                .disabled(!forth.isConnected)

                Button("Open EditForth Folder") {
                    ForthMenuSupport.openUserTree()
                }
            }

            // Cold-bootstrap Loading/Finished chatter is retained in the companion
            // and omitted from the console at start; same action as 64Forth Help.
            CommandGroup(after: .help) {
                Button("Show Boot Messages") {
                    ForthMenuSupport.showBootMessages(forth: forth)
                }
                .disabled(!forth.isConnected)
                .help("Append cold-bootstrap Loading / Finished messages to the Forth console (survives CLS).")
            }
        }
    }

    private func bumpFont(_ delta: Double) {
        let key = "editorFontSize"
        let current = UserDefaults.standard.object(forKey: key) as? Double ?? 13
        let next = min(32, max(9, current + delta))
        UserDefaults.standard.set(next, forKey: key)
    }

    /// View → Wrap at Column → Other… (40…300 character columns).
    private func promptWrapColumn() {
        let alert = NSAlert()
        alert.messageText = "Wrap at Column"
        alert.informativeText = "Soft-wrap at this many monospaced character columns (40–300)."
        alert.alertStyle = .informational
        alert.addButton(withTitle: "OK")
        alert.addButton(withTitle: "Cancel")
        let field = NSTextField(string: "\(wrapColumn)")
        field.frame = NSRect(x: 0, y: 0, width: 80, height: 24)
        alert.accessoryView = field
        alert.window.initialFirstResponder = field
        guard alert.runModal() == .alertFirstButtonReturn else { return }
        let n = Int(field.stringValue.trimmingCharacters(in: .whitespacesAndNewlines)) ?? wrapColumn
        wrapColumn = min(300, max(40, n))
        wrapMode = "column"
    }
}
