//
//  EditForthMain.swift
//  EditForth
//
//  One executable, two processes. The editor is the normal launch.
//  `--companion` is the headless kernel on edit.sock.
//  `--agent` is a headless eval that prints to stdout and exits.
//

import Foundation
import SwiftUI

@main
nonisolated enum EditForthMain {
    static func main() {
        if AskForthHeadless.isRequested {
            AskForthHeadless.runAndExit()
        }
        if AgentChannel.isRequested {
            AgentChannel.runAndExit()
        }
        // A saved app carries appsave.img. This process does not, so the
        // editor and the companion stay the normal launch.
        if AppSaveImage.isTurnkey {
            AppSaveApp.main()
            return
        }
        if CompanionChannel.isRequested {
            CompanionChannel.run()
            return
        }
        SixtyFourEditApp.main()
    }
}
