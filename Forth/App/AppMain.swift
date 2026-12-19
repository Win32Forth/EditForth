//
//  AppMain.swift
//  64Forth
//
//  Public domain.
//
//  Process entry: agent/headless channel or normal SwiftUI GUI.
//

import Foundation

@main
enum AppMain {
    static func main() {
        if AgentChannel.isRequested {
            AgentChannel.runAndExit()
        }
        if AppSaveImage.isTurnkey {
            SixtyFourForthApp.main()
            return
        }
        if CompanionChannel.isRequested {
            CompanionChannel.run()
            return
        }
        // Normal interactive product.
        ForthEditorServer.shared.start()
        SixtyFourForthApp.main()
    }
}
