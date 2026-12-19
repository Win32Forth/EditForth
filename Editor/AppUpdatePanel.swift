import Observation
import SwiftUI

/// The notice that a newer EditForth is on GitHub, and the progress of Install.
struct AppUpdatePanel: View {
    @Bindable var updates: AppUpdateController

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Update EditForth")
                .font(.system(size: 15, weight: .semibold))
                .accessibilityIdentifier("Update EditForth")
            message
                .font(.callout)
                .fixedSize(horizontal: false, vertical: true)
            buttons
        }
        .padding(20)
        .frame(width: 460)
        .interactiveDismissDisabled(updates.busy || updates.quittingForInstall)
    }

    @ViewBuilder
    private var message: some View {
        switch updates.phase {
        case .idle, .checking:
            Text("Looking for a newer EditForth on GitHub.")
        case .available(let version):
            VStack(alignment: .leading, spacing: 8) {
                Text("EditForth \(version) is available.")
                Text("The new app is downloaded into Downloads. The disk image stays there, so you can install this version again later. \(updates.placeNote)")
            }
        case .downloading(let fraction):
            VStack(alignment: .leading, spacing: 8) {
                ProgressView(value: fraction)
                Text("Downloading the new app into Downloads. \(Int((fraction * 100).rounded()))%")
            }
        case .verifying:
            VStack(alignment: .leading, spacing: 8) {
                ProgressView()
                Text("Checking the signature.")
            }
        case .upToDate(let version):
            Text("EditForth \(version) is the current release.")
        case .failed(let message):
            Text(message)
        }
    }

    @ViewBuilder
    private var buttons: some View {
        HStack {
            switch updates.phase {
            case .available:
                Button("Install") { updates.install() }
                    .keyboardShortcut(.defaultAction)
                    .accessibilityIdentifier("Install Update")
                Spacer()
                Button("Later") { updates.dismiss() }
            case .checking, .downloading, .verifying:
                Spacer()
                Button("Cancel") { updates.dismiss() }
                    .disabled(updates.quittingForInstall)
            case .idle, .upToDate, .failed:
                Spacer()
                Button("Done") { updates.dismiss() }
                    .keyboardShortcut(.defaultAction)
            }
        }
    }
}
