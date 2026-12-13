//
//  WebBrowserView.swift
//  EditForth
//
//  Chrome + WKWebView for a WebSession tab. Back/Forward sit at the top left.
//

import SwiftUI
import WebKit

struct WebBrowserView: View {
    @ObservedObject var session: WebSession
    var onSendToAskForth: () -> Void
    @FocusState private var addressFocused: Bool

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 8) {
                Button {
                    session.goBack()
                } label: {
                    Image(systemName: "chevron.backward")
                }
                .buttonStyle(.borderless)
                .disabled(!session.canGoBack)
                .help("Back")
                .accessibilityLabel("Back")

                Button {
                    session.goForward()
                } label: {
                    Image(systemName: "chevron.forward")
                }
                .buttonStyle(.borderless)
                .disabled(!session.canGoForward)
                .help("Forward")
                .accessibilityLabel("Forward")

                TextField("Search or enter address", text: $session.address)
                    .textFieldStyle(.roundedBorder)
                    .font(.system(.body, design: .monospaced))
                    .focused($addressFocused)
                    .help("Type a URL (forth-standard.org) or a search (OPEN-FILE Forth) and press Return / Go")
                    .onSubmit { session.loadAddressField() }

                Button("Go") {
                    session.loadAddressField()
                }
                .disabled(session.address.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                .help("Open the address, or search DuckDuckGo when the field is not a URL")

                Button {
                    session.reload()
                } label: {
                    Image(systemName: "arrow.clockwise")
                }
                .buttonStyle(.borderless)
                .help("Reload")

                Button("Send to Ask Forth") {
                    onSendToAskForth()
                }
                .help("Append this page’s URL to the Ask Forth Prompt and show the panel")
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 6)
            .background(Color(nsColor: .controlBackgroundColor))
            .overlay(alignment: .bottom) {
                Rectangle()
                    .fill(Color(nsColor: .separatorColor))
                    .frame(height: 1)
            }

            if session.isLoading {
                ProgressView()
                    .progressViewStyle(.linear)
                    .frame(height: 2)
            }

            WebViewHost(webView: session.webView)
                .frame(maxWidth: .infinity, maxHeight: .infinity)

            hoverLinkBar
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .onAppear { applyPendingAddressFocus() }
        .onChange(of: session.pendingAddressFocus) { _, pending in
            if pending { applyPendingAddressFocus() }
        }
    }

    private func applyPendingAddressFocus() {
        guard session.pendingAddressFocus else { return }
        session.pendingAddressFocus = false
        // Defer so the tab chrome exists before focusing.
        DispatchQueue.main.async {
            addressFocused = true
        }
    }

    /// One-line URL of the link under the pointer, above Engine Connected.
    private var hoverLinkBar: some View {
        Text(session.hoveredLink ?? " ")
            .font(.system(.caption, design: .monospaced))
            .foregroundStyle(.secondary)
            .lineLimit(1)
            .truncationMode(.middle)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .background(Color(nsColor: .controlBackgroundColor))
            .overlay(alignment: .top) {
                Rectangle()
                    .fill(Color(nsColor: .separatorColor))
                    .frame(height: 1)
            }
            .accessibilityLabel("Link")
            .accessibilityValue(session.hoveredLink ?? "")
    }
}

/// Hosts a session-owned WKWebView. SwiftUI reuses one representable when
/// switching Web tabs, so a container swaps the view in `updateNSView`.
private struct WebViewHost: NSViewRepresentable {
    let webView: WKWebView

    func makeNSView(context: Context) -> WebViewContainer {
        let box = WebViewContainer()
        box.host(webView)
        return box
    }

    func updateNSView(_ nsView: WebViewContainer, context: Context) {
        nsView.host(webView)
    }

    static func dismantleNSView(_ nsView: WebViewContainer, coordinator: ()) {
        nsView.releaseIfStillHosted()
    }
}

private final class WebViewContainer: NSView {
    private var hosted: WKWebView?

    func host(_ webView: WKWebView) {
        guard hosted !== webView else {
            layoutHosted()
            return
        }
        if hosted?.superview === self {
            hosted?.removeFromSuperview()
        }
        hosted = webView
        if webView.superview !== self {
            webView.removeFromSuperview()
            webView.autoresizingMask = [.width, .height]
            addSubview(webView)
        }
        layoutHosted()
    }

    func releaseIfStillHosted() {
        if hosted?.superview === self {
            hosted?.removeFromSuperview()
        }
        hosted = nil
    }

    override func layout() {
        super.layout()
        layoutHosted()
    }

    private func layoutHosted() {
        hosted?.frame = bounds
    }
}
