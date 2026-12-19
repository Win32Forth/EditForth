//
//  AppSaveApp.swift
//  EditForth
//
//  Console for an APPSAVE app. The editor does not open.
//  This type is not the process entry; EditForthMain calls it only
//  when Contents/Resources/appsave.img is present.
//

import AppKit
import SwiftUI

#if os(macOS)
final class AppSaveDelegate: NSObject, NSApplicationDelegate {
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        true
    }
}
#endif

struct AppSaveApp: App {
    #if os(macOS)
    @NSApplicationDelegateAdaptor(AppSaveDelegate.self) private var appDelegate
    #endif

    var body: some Scene {
        WindowGroup {
            ConsoleView()
                .frame(minWidth: 640, minHeight: 400)
        }
    }
}
