//
//  WebSession.swift
//  EditForth
//
//  Read-only WKWebView tab for browsing local HTML and the web (Ask Forth /
//  forth-standard.org). Not an HTML source editor. Link clicks stay in this
//  tab; Back/Forward use WebKit history. Command-click and target=_blank
//  ask the workspace to open a new Web tab.
//

import AppKit
import Foundation
import WebKit
import Combine

@MainActor
final class WebSession: NSObject, Identifiable, ObservableObject {
    let id = UUID()
    let webView: WKWebView

    @Published var title: String
    /// Address field text (may differ from webView.url while editing).
    @Published var address: String
    @Published var canGoBack = false
    @Published var canGoForward = false
    @Published var isLoading = false
    /// When true, the browser chrome should focus (and select) the address field.
    @Published var pendingAddressFocus = false
    /// Absolute URL of the `<a>` under the pointer, or nil when the pointer is not on a link.
    @Published var hoveredLink: String?
    /// Local HTML file this tab was opened from. Kept after in-page navigation.
    let sourceFileURL: URL?
    /// Command-click that never reaches `createWebViewWith`: workspace opens `url`.
    var onOpenInNewWindow: ((URL) -> Void)?
    /// `target=_blank` / Command-click: workspace adopts this session's WKWebView.
    var onAdoptSession: ((WebSession) -> Void)?
    /// In-flight WKDownloads (delegate is weak; keep the objects alive).
    private var activeDownloads: [WKDownload] = []
    /// Destination for each WKDownload, used to reveal the file when it finishes.
    private var downloadDestinations: [ObjectIdentifier: URL] = [:]
    /// JS → Swift hover URL. `WKUserContentController` retains this.
    private let hoverBridge = WebHoverBridge()

    /// Default home page for **View → Open Web Page**.
    static let defaultHomeURL = URL(string: "https://forth-standard.org/")!

    /// `.html` / `.htm` open as Web tabs, not as source buffers.
    static func isHTMLFile(_ url: URL) -> Bool {
        let ext = url.pathExtension.lowercased()
        return ext == "html" || ext == "htm"
    }

    /// Schemes the embedded browser will load.
    static func allowsNavigation(to url: URL) -> Bool {
        let scheme = (url.scheme ?? "").lowercased()
        switch scheme {
        case "http", "https", "about", "blob", "data", "file":
            return true
        default:
            return false
        }
    }

    convenience init(url: URL) {
        let config = WKWebViewConfiguration()
        config.defaultWebpagePreferences.allowsContentJavaScript = true
        self.init(configuration: config, opening: url, loadImmediately: true)
    }

    /// `loadImmediately` is false when WebKit will load into the view returned
    /// from `createWebViewWith`.
    init(configuration: WKWebViewConfiguration, opening url: URL, loadImmediately: Bool) {
        let wv = EditForthWebView(frame: .zero, configuration: configuration)
        self.webView = wv
        if url.isFileURL {
            self.title = url.lastPathComponent
            self.sourceFileURL = url.standardizedFileURL
        } else {
            self.title = url.host ?? "Web"
            self.sourceFileURL = nil
        }
        self.address = url.absoluteString
        super.init()
        hoverBridge.session = self
        wv.onHoveredLink = { [weak self] href in
            self?.hoveredLink = href
        }
        wv.hoveredLinkProvider = { [weak self] in
            self?.hoveredLink
        }
        wv.onDownloadLinkedFile = { [weak self] url in
            self?.downloadResource(url)
        }
        installHoverReporting(on: wv)
        wv.navigationDelegate = self
        wv.uiDelegate = self
        wv.allowsBackForwardNavigationGestures = true
        if loadImmediately {
            load(url)
        }
    }

    /// Mouseover of `<a href>` posts the absolute URL; leaving the view clears it.
    private func installHoverReporting(on webView: WKWebView) {
        let ucc = webView.configuration.userContentController
        ucc.removeScriptMessageHandler(forName: Self.hoverHandlerName)
        ucc.add(hoverBridge, contentWorld: .defaultClient, name: Self.hoverHandlerName)
        ucc.addUserScript(
            WKUserScript(
                source: Self.hoverUserScript,
                injectionTime: .atDocumentEnd,
                forMainFrameOnly: false,
                in: .defaultClient
            )
        )
    }

    private static let hoverHandlerName = "editForthHover"

    /// Isolated-world script so CSP on the page does not block it.
    private static let hoverUserScript = """
    (function() {
      if (window.__editForthHover) return;
      window.__editForthHover = true;
      function hrefFrom(node) {
        if (!node || !node.closest) return '';
        var a = node.closest('a');
        if (!a) return '';
        return a.href || a.getAttribute('href') || '';
      }
      function send(h) {
        try { window.webkit.messageHandlers.editForthHover.postMessage(h || ''); } catch (e) {}
      }
      document.addEventListener('mouseover', function(e) { send(hrefFrom(e.target)); }, true);
      document.addEventListener('mouseout', function(e) {
        if (!hrefFrom(e.relatedTarget)) send('');
      }, true);
    })();
    """

    var currentURL: URL? { webView.url }

    func load(_ url: URL) {
        address = url.absoluteString
        if url.isFileURL {
            let accessRoot = url.deletingLastPathComponent()
            webView.loadFileURL(url, allowingReadAccessTo: accessRoot)
        } else {
            webView.load(URLRequest(url: url))
        }
    }

    func goBack() {
        guard webView.canGoBack else { return }
        webView.goBack()
    }

    func goForward() {
        guard webView.canGoForward else { return }
        webView.goForward()
    }

    func reload() {
        webView.reload()
    }

    func requestAddressFocus() {
        pendingAddressFocus = true
    }

    /// Omnibox: navigate if the field looks like a URL / host; otherwise DuckDuckGo search.
    func loadAddressField() {
        let s = address.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !s.isEmpty else { return }
        guard let url = Self.urlForAddressField(s) else { return }
        load(url)
    }

    /// Resolve address-bar text to a navigation URL (https host or DuckDuckGo search).
    static func urlForAddressField(_ raw: String) -> URL? {
        let s = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !s.isEmpty else { return nil }

        if let url = URL(string: s),
           let scheme = url.scheme?.lowercased(),
           ["http", "https", "file", "about"].contains(scheme) {
            return url
        }

        if looksLikeNavigableHost(s) {
            let withScheme = s.contains("://") ? s : "https://" + s
            return URL(string: withScheme)
        }

        var allowed = CharacterSet.urlQueryAllowed
        allowed.remove(charactersIn: "&+=")
        let encoded = s.addingPercentEncoding(withAllowedCharacters: allowed) ?? s
        return URL(string: "https://duckduckgo.com/?q=\(encoded)")
    }

    /// Host-like (no spaces): `forth-standard.org`, `localhost:8080`, `127.0.0.1`.
    private static func looksLikeNavigableHost(_ s: String) -> Bool {
        if s.contains(where: { $0.isWhitespace }) { return false }
        let lower = s.lowercased()
        if lower == "localhost" || lower.hasPrefix("localhost:") { return true }
        if lower.hasPrefix("127.0.0.1") { return true }
        // Domain or dotted host with optional path/query (no spaces).
        guard s.contains(".") else { return false }
        // Reject a lone trailing dot.
        if s.hasSuffix(".") && s.filter({ $0 == "." }).count == 1 { return false }
        return true
    }

    private func refreshChrome() {
        if let page = webView.title?.trimmingCharacters(in: .whitespacesAndNewlines).nonEmpty {
            title = page
        } else if let url = webView.url, url.isFileURL {
            title = url.lastPathComponent
        } else if let host = webView.url?.host {
            title = host
        }
        if let url = webView.url {
            address = url.absoluteString
        }
        canGoBack = webView.canGoBack
        canGoForward = webView.canGoForward
        isLoading = webView.isLoading
    }
}

extension WebSession: WKNavigationDelegate {
    func webView(_ webView: WKWebView, didStartProvisionalNavigation navigation: WKNavigation!) {
        isLoading = true
        hoveredLink = nil
        refreshChrome()
    }

    func webView(_ webView: WKWebView, didCommit navigation: WKNavigation!) {
        refreshChrome()
    }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        isLoading = false
        refreshChrome()
    }

    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
        isLoading = false
        refreshChrome()
    }

    func webView(
        _ webView: WKWebView,
        didFailProvisionalNavigation navigation: WKNavigation!,
        withError error: Error
    ) {
        isLoading = false
        refreshChrome()
    }

    func webView(
        _ webView: WKWebView,
        decidePolicyFor navigationAction: WKNavigationAction,
        decisionHandler: @escaping (WKNavigationActionPolicy) -> Void
    ) {
        guard let url = navigationAction.request.url else {
            decisionHandler(.cancel)
            return
        }
        guard Self.allowsNavigation(to: url) else {
            decisionHandler(.cancel)
            return
        }
        if navigationAction.shouldPerformDownload {
            decisionHandler(.cancel)
            downloadResource(url)
            return
        }
        if shouldOpenInNewWindow(navigationAction) {
            if navigationAction.targetFrame == nil {
                // New-window Command-click: `createWebViewWith` receives the load.
                decisionHandler(.allow)
                return
            }
            decisionHandler(.cancel)
            openInNewWindow(url)
            return
        }
        decisionHandler(.allow)
    }

    func webView(
        _ webView: WKWebView,
        decidePolicyFor navigationResponse: WKNavigationResponse,
        decisionHandler: @escaping (WKNavigationResponsePolicy) -> Void
    ) {
        if navigationResponse.canShowMIMEType {
            decisionHandler(.allow)
        } else {
            decisionHandler(.download)
        }
    }

    func webView(
        _ webView: WKWebView,
        navigationAction: WKNavigationAction,
        didBecome download: WKDownload
    ) {
        attach(download)
    }

    func webView(
        _ webView: WKWebView,
        navigationResponse: WKNavigationResponse,
        didBecome download: WKDownload
    ) {
        attach(download)
    }

    private func attach(_ download: WKDownload) {
        download.delegate = self
        activeDownloads.append(download)
    }

    /// Command-click a link (⌘ unions the live event; some WebKit deliveries omit it).
    private func shouldOpenInNewWindow(_ action: WKNavigationAction) -> Bool {
        guard action.navigationType == .linkActivated else { return false }
        var flags = action.modifierFlags
        flags.formUnion(NSEvent.modifierFlags)
        return flags.contains(.command)
    }

    private func openInNewWindow(_ url: URL) {
        DispatchQueue.main.async { [weak self] in
            self?.onOpenInNewWindow?(url)
        }
    }
}

extension WebSession: WKDownloadDelegate {
    func download(
        _ download: WKDownload,
        decideDestinationUsing response: URLResponse,
        suggestedFilename: String,
        completionHandler: @escaping (URL?) -> Void
    ) {
        let name = WebDownloadIO.sanitizedFilename(suggestedFilename.isEmpty ? (response.url?.lastPathComponent ?? "") : suggestedFilename)
        guard let dest = WebDownloadIO.uniqueURLInDownloads(filename: name) else {
            completionHandler(nil)
            return
        }
        downloadDestinations[ObjectIdentifier(download)] = dest
        completionHandler(dest)
    }

    func downloadDidFinish(_ download: WKDownload) {
        let id = ObjectIdentifier(download)
        let dest = downloadDestinations[id]
        finish(download)
        if let dest {
            NotificationCenter.default.post(
                name: ForthMenuSupport.didDownloadFileNotification,
                object: dest
            )
        }
    }

    func download(_ download: WKDownload, didFailWithError error: Error, resumeData: Data?) {
        finish(download)
        WebDownloadIO.presentFailure(error.localizedDescription)
    }

    private func finish(_ download: WKDownload) {
        let id = ObjectIdentifier(download)
        downloadDestinations[id] = nil
        activeDownloads.removeAll { $0 === download }
    }

    /// Viewer pages (GitHub `/blob/`, theForthNet `current-view`) fetch the sibling raw file.
    fileprivate func downloadResource(_ url: URL) {
        guard let fetch = WebDownloadIO.downloadableURL(from: url, pageURL: webView.url) else {
            WebDownloadIO.presentFailure("Unsupported URL: \(url.absoluteString)")
            return
        }
        startURLSessionDownload(from: fetch)
    }

    private func startURLSessionDownload(from url: URL) {
        let request = URLRequest(url: url)
        let suggested = url.lastPathComponent
        URLSession.shared.downloadTask(with: request) { tempURL, response, error in
            if let error {
                DispatchQueue.main.async {
                    WebDownloadIO.presentFailure(error.localizedDescription)
                }
                return
            }
            if let http = response as? HTTPURLResponse, !(200...299).contains(http.statusCode) {
                DispatchQueue.main.async {
                    WebDownloadIO.presentFailure("The server returned \(http.statusCode) for \(url.lastPathComponent).")
                }
                return
            }
            guard let tempURL else {
                DispatchQueue.main.async {
                    WebDownloadIO.presentFailure("The download of \(url.lastPathComponent) produced no file.")
                }
                return
            }
            let name = WebDownloadIO.sanitizedFilename(suggested)
            guard let dest = WebDownloadIO.uniqueURLInDownloads(filename: name) else {
                DispatchQueue.main.async {
                    WebDownloadIO.presentFailure("Could not create a file in the EditForth Downloads folder.")
                }
                return
            }
            do {
                try FileManager.default.moveItem(at: tempURL, to: dest)
                DispatchQueue.main.async {
                    NotificationCenter.default.post(
                        name: ForthMenuSupport.didDownloadFileNotification,
                        object: dest
                    )
                }
            } catch {
                DispatchQueue.main.async {
                    WebDownloadIO.presentFailure(error.localizedDescription)
                }
            }
        }.resume()
    }
}

/// File-side helpers for Web tab downloads (safe off the main actor).
private enum WebDownloadIO {
    /// Resolve a context-menu / hover URL to an http(s) file URLSession can fetch.
    /// GitHub often hands `blob:`, `about:blank`, or a relative `#L12` / `/raw/` href.
    static func downloadableURL(from url: URL, pageURL: URL?) -> URL? {
        let resolved = resolvedHTTPURL(from: url, pageURL: pageURL)
            ?? pageURL.flatMap { resolvedHTTPURL(from: $0, pageURL: nil) }
        guard let resolved else { return nil }
        return rawFileURL(from: resolved) ?? resolved
    }

    /// Absolute http(s) URL, using the page as base for relative / fragment / blob / about links.
    static func resolvedHTTPURL(from url: URL, pageURL: URL?) -> URL? {
        let scheme = (url.scheme ?? "").lowercased()
        if scheme == "http" || scheme == "https" {
            return strippingFragment(url)
        }
        if let page = pageURL {
            if scheme.isEmpty || scheme == "about" || scheme == "blob" || scheme == "javascript" || scheme == "data" {
                if scheme.isEmpty, let abs = URL(string: url.relativeString, relativeTo: page)?.absoluteURL {
                    let absScheme = (abs.scheme ?? "").lowercased()
                    if absScheme == "http" || absScheme == "https" {
                        return strippingFragment(abs)
                    }
                }
                return strippingFragment(page)
            }
        }
        return nil
    }

    static func strippingFragment(_ url: URL) -> URL {
        var parts = URLComponents(url: url, resolvingAgainstBaseURL: true)
        parts?.fragment = nil
        return parts?.url ?? url
    }

    /// HTML viewer URLs whose body is not the file. Download the sibling raw URL.
    static func rawFileURL(from url: URL) -> URL? {
        rawGitHubFileURL(from: url) ?? rawTheForthNetFileURL(from: url)
    }

    /// GitHub `/blob/` and `/raw/` pages. Download `raw.githubusercontent.com` instead.
    static func rawGitHubFileURL(from url: URL) -> URL? {
        guard let host = url.host?.lowercased() else { return nil }
        guard host == "github.com" || host == "www.github.com" else { return nil }
        let parts = url.path.split(separator: "/").map(String.init)
        guard parts.count >= 5, parts[2] == "blob" || parts[2] == "raw" else { return nil }
        let owner = parts[0]
        let repo = parts[1]
        let rest = parts[3...].joined(separator: "/")
        guard !rest.isEmpty else { return nil }
        return URL(string: "https://raw.githubusercontent.com/\(owner)/\(repo)/\(rest)")
    }

    /// theForthNet `/package/{name}/{ref}-view/{file}` is an HTML listing.
    /// The file is `/package/{name}/{ref}/{file}` (`text/x-fortran` for `.f`).
    static func rawTheForthNetFileURL(from url: URL) -> URL? {
        guard let host = url.host?.lowercased() else { return nil }
        guard host == "theforth.net" || host == "www.theforth.net" else { return nil }
        let parts = url.path.split(separator: "/").map(String.init)
        guard parts.count >= 4, parts[0] == "package" else { return nil }
        let viewSeg = parts[2]
        guard viewSeg.hasSuffix("-view"), viewSeg.count > 5 else { return nil }
        let ref = String(viewSeg.dropLast(5))
        guard !ref.isEmpty else { return nil }
        let filePath = parts[3...].joined(separator: "/")
        guard !filePath.isEmpty, !filePath.contains(":") else { return nil }
        var raw = "https://theforth.net/package/\(parts[1])/\(ref)/\(filePath)"
        if let query = url.query, !query.isEmpty {
            raw += "?" + query
        }
        return URL(string: raw)
    }

    static func uniqueURLInDownloads(filename: String) -> URL? {
        let downloads = ForthMenuSupport.ensureDownloadsFolder()
        let ext = (filename as NSString).pathExtension
        let stem = (filename as NSString).deletingPathExtension
        let base = stem.isEmpty ? "download" : stem
        var candidate = downloads.appendingPathComponent(filename.isEmpty ? "download" : filename)
        var n = 1
        while FileManager.default.fileExists(atPath: candidate.path) {
            let numbered = ext.isEmpty ? "\(base)-\(n)" : "\(base)-\(n).\(ext)"
            candidate = downloads.appendingPathComponent(numbered)
            n += 1
        }
        return candidate
    }

    static func sanitizedFilename(_ raw: String) -> String {
        let leaf = (raw as NSString).lastPathComponent
            .replacingOccurrences(of: ":", with: "-")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        return leaf.isEmpty ? "download" : leaf
    }

    static func presentFailure(_ detail: String) {
        let alert = NSAlert()
        alert.messageText = "Download failed"
        alert.informativeText = detail
        alert.alertStyle = .warning
        alert.runModal()
    }
}

/// WKWebView that owns **Download to EditForth**. WebKit’s stock item often
/// never starts a download for HTML viewer URLs, so the action is replaced.
private final class EditForthWebView: WKWebView {
    enum ContextMenuIntent {
        case download
    }

    var onHoveredLink: ((String?) -> Void)?
    var hoveredLinkProvider: (() -> String?)?
    var onDownloadLinkedFile: ((URL) -> Void)?
    /// Set while **Download to EditForth** hijacks Open in New Window for the URL.
    var contextMenuIntent: ContextMenuIntent?
    private var capturedHoverURL: URL?
    private var hoverTracking: NSTrackingArea?

    override func willOpenMenu(_ menu: NSMenu, with event: NSEvent) {
        super.willOpenMenu(menu, with: event)
        if let href = hoveredLinkProvider?(), let url = URL(string: href) {
            capturedHoverURL = url
        } else {
            capturedHoverURL = nil
        }
        let openLink = item(in: menu, id: "WKMenuItemIdentifierOpenLinkInNewWindow")
        let openImage = item(in: menu, id: "WKMenuItemIdentifierOpenImageInNewWindow")
        let openMedia = item(in: menu, id: "WKMenuItemIdentifierOpenMediaInNewWindow")
        for item in menu.items {
            let hijack: NSMenuItem?
            switch item.identifier?.rawValue {
            case "WKMenuItemIdentifierDownloadLinkedFile":
                hijack = openLink
            case "WKMenuItemIdentifierDownloadImage":
                hijack = openImage ?? openLink
            case "WKMenuItemIdentifierDownloadMedia":
                hijack = openMedia ?? openLink
            default:
                continue
            }
            item.title = "Download to EditForth"
            item.target = self
            item.action = #selector(downloadFromContextMenu(_:))
            item.representedObject = hijack
        }
    }

    override func didCloseMenu(_ menu: NSMenu, with event: NSEvent?) {
        super.didCloseMenu(menu, with: event)
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) { [weak self] in
            self?.contextMenuIntent = nil
        }
    }

    @objc private func downloadFromContextMenu(_ sender: NSMenuItem) {
        if let url = capturedHoverURL {
            onDownloadLinkedFile?(url)
            return
        }
        contextMenuIntent = .download
        if let original = sender.representedObject as? NSMenuItem,
           let action = original.action,
           let target = original.target {
            _ = target.perform(action, with: original)
            return
        }
        contextMenuIntent = nil
        WebDownloadIO.presentFailure("Could not find a link to download.")
    }

    private func item(in menu: NSMenu, id: String) -> NSMenuItem? {
        menu.items.first { $0.identifier?.rawValue == id }
    }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let hoverTracking {
            removeTrackingArea(hoverTracking)
        }
        let area = NSTrackingArea(
            rect: bounds,
            options: [.mouseEnteredAndExited, .activeInKeyWindow, .inVisibleRect],
            owner: self,
            userInfo: nil
        )
        hoverTracking = area
        addTrackingArea(area)
    }

    override func mouseExited(with event: NSEvent) {
        super.mouseExited(with: event)
        onHoveredLink?(nil)
    }
}

/// `WKScriptMessageHandler` for link hover. The content controller retains this.
private final class WebHoverBridge: NSObject, WKScriptMessageHandler {
    weak var session: WebSession?

    func userContentController(
        _ userContentController: WKUserContentController,
        didReceive message: WKScriptMessage
    ) {
        let text = (message.body as? String)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let href = text.isEmpty ? nil : text
        Task { @MainActor [weak session] in
            session?.hoveredLink = href
        }
    }
}

extension WebSession: WKUIDelegate {
    /// Command-click, `target=_blank`, and window.open: return a WKWebView
    /// built from WebKit's configuration so the navigation loads in the new tab.
    func webView(
        _ webView: WKWebView,
        createWebViewWith configuration: WKWebViewConfiguration,
        for navigationAction: WKNavigationAction,
        windowFeatures: WKWindowFeatures
    ) -> WKWebView? {
        if let host = webView as? EditForthWebView, host.contextMenuIntent == .download {
            host.contextMenuIntent = nil
            if let url = navigationAction.request.url, Self.allowsNavigation(to: url) {
                downloadResource(url)
            } else {
                WebDownloadIO.presentFailure("Could not find a link to download.")
            }
            return nil
        }
        let url = navigationAction.request.url ?? URL(string: "about:blank")!
        guard Self.allowsNavigation(to: url) else { return nil }
        let session = WebSession(configuration: configuration, opening: url, loadImmediately: false)
        onAdoptSession?(session)
        return session.webView
    }
}

private extension String {
    var nonEmpty: String? {
        let t = trimmingCharacters(in: .whitespacesAndNewlines)
        return t.isEmpty ? nil : t
    }
}
