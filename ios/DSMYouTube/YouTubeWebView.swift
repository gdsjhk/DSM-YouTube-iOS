import SwiftUI
import WebKit
import Combine

enum DSMTab: String, CaseIterable {
    case home
    case shorts
    case subscriptions
    case you

    var title: String {
        switch self {
        case .home: return "Home"
        case .shorts: return "Shorts"
        case .subscriptions: return "Subscriptions"
        case .you: return "You"
        }
    }

    var systemIcon: String {
        switch self {
        case .home: return "house.fill"
        case .shorts: return "bolt.circle.fill"
        case .subscriptions: return "play.square.stack.fill"
        case .you: return "person.crop.circle.fill"
        }
    }

    var fallbackURL: String {
        switch self {
        case .home: return "https://m.youtube.com/"
        case .shorts: return "https://m.youtube.com/shorts"
        case .subscriptions: return "https://m.youtube.com/feed/subscriptions"
        case .you: return "https://m.youtube.com/feed/library"
        }
    }
}

final class WebViewController: ObservableObject {
    @Published var progress: Double = 0.0
    @Published var isLoading: Bool = false
    @Published var canGoBack: Bool = false
    @Published var currentURL: URL?

    weak var webView: WKWebView?
    var onOpenSearchRequested: (() -> Void)?
    var onVoiceSearchRequested: (() -> Void)?

    func load(urlString: String) {
        guard let url = URL(string: urlString) else { return }
        webView?.load(URLRequest(url: url))
    }

    func search(query: String) {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty,
              let encoded = trimmed.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) else {
            return
        }
        load(urlString: "https://m.youtube.com/results?search_query=\(encoded)")
    }

    func navigateTab(_ tab: DSMTab) {
        let js = "if (window.__dsmNavigateTab) { window.__dsmNavigateTab('\(tab.rawValue)', '\(tab.fallbackURL)'); } else { window.location.href = '\(tab.fallbackURL)'; }"
        webView?.evaluateJavaScript(js, completionHandler: nil)
    }

    func setBackgroundPlayEnabled(_ enabled: Bool) {
        let flag = enabled ? "true" : "false"
        webView?.evaluateJavaScript("window.__dsmBgPlayEnabled = \(flag);", completionHandler: nil)
    }

    func triggerPiP(completion: @escaping (Bool) -> Void) {
        let js = "window.__dsmEnterPiP ? window.__dsmEnterPiP() : false;"
        webView?.evaluateJavaScript(js) { result, _ in
            let success = (result as? Bool) ?? false
            DispatchQueue.main.async {
                completion(success)
            }
        }
    }

    func goBack() {
        webView?.goBack()
    }

    func reload() {
        webView?.reload()
    }
}

struct YouTubeWebView: UIViewRepresentable {
    @ObservedObject var controller: WebViewController
    let initialURL: String
    let backgroundPlayEnabled: Bool

    func makeCoordinator() -> Coordinator {
        Coordinator(controller: controller)
    }

    func makeUIView(context: Context) -> WKWebView {
        let contentController = WKUserContentController()
        let startScript = WKUserScript(
            source: YouTubeAdBlocker.adBlockJS,
            injectionTime: .atDocumentStart,
            forMainFrameOnly: false
        )
        let endScript = WKUserScript(
            source: YouTubeAdBlocker.adBlockJS,
            injectionTime: .atDocumentEnd,
            forMainFrameOnly: false
        )
        contentController.addUserScript(startScript)
        contentController.addUserScript(endScript)
        contentController.add(context.coordinator, name: "dsmBridge")

        let config = WKWebViewConfiguration()
        config.userContentController = contentController
        config.allowsInlineMediaPlayback = true
        config.allowsPictureInPictureMediaPlayback = true
        config.allowsAirPlayForMediaPlayback = true
        config.mediaTypesRequiringUserActionForPlayback = []
        config.defaultWebpagePreferences.allowsContentJavaScript = true

        let webView = WKWebView(frame: .zero, configuration: config)
        webView.navigationDelegate = context.coordinator
        webView.uiDelegate = context.coordinator
        webView.isOpaque = false
        webView.backgroundColor = UIColor(red: 15/255, green: 15/255, blue: 15/255, alpha: 1.0)
        webView.scrollView.backgroundColor = UIColor(red: 15/255, green: 15/255, blue: 15/255, alpha: 1.0)
        webView.allowsBackForwardNavigationGestures = true
        webView.scrollView.showsVerticalScrollIndicator = false
        webView.scrollView.showsHorizontalScrollIndicator = false
        webView.customUserAgent = "Mozilla/5.0 (iPhone; CPU iPhone OS 17_5 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/17.5 Mobile/15E148 Safari/604.1"

        // Pull-to-refresh
        let refreshControl = UIRefreshControl()
        refreshControl.tintColor = UIColor.red
        refreshControl.addTarget(context.coordinator, action: #selector(Coordinator.handleRefresh(_:)), for: .valueChanged)
        webView.scrollView.refreshControl = refreshControl

        context.coordinator.observe(webView: webView)
        controller.webView = webView

        // Compile & attach native WKContentRuleList, then load YouTube
        YouTubeAdBlocker.compileContentRuleList { ruleList in
            if let ruleList = ruleList {
                webView.configuration.userContentController.add(ruleList)
            }
            if let url = URL(string: initialURL) {
                webView.load(URLRequest(url: url))
            }
        }

        return webView
    }

    func updateUIView(_ uiView: WKWebView, context: Context) {
        let flag = backgroundPlayEnabled ? "true" : "false"
        uiView.evaluateJavaScript("window.__dsmBgPlayEnabled = \(flag);", completionHandler: nil)
    }

    final class Coordinator: NSObject, WKNavigationDelegate, WKUIDelegate, WKScriptMessageHandler {
        private let controller: WebViewController
        private var progressObs: NSKeyValueObservation?
        private var loadingObs: NSKeyValueObservation?
        private var canGoBackObs: NSKeyValueObservation?
        private var urlObs: NSKeyValueObservation?

        init(controller: WebViewController) {
            self.controller = controller
        }

        func observe(webView: WKWebView) {
            progressObs = webView.observe(\.estimatedProgress, options: [.new]) { [weak self] wv, _ in
                DispatchQueue.main.async {
                    self?.controller.progress = wv.estimatedProgress
                }
            }
            loadingObs = webView.observe(\.isLoading, options: [.new]) { [weak self] wv, _ in
                DispatchQueue.main.async {
                    self?.controller.isLoading = wv.isLoading
                }
            }
            canGoBackObs = webView.observe(\.canGoBack, options: [.new]) { [weak self] wv, _ in
                DispatchQueue.main.async {
                    self?.controller.canGoBack = wv.canGoBack
                }
            }
            urlObs = webView.observe(\.url, options: [.new]) { [weak self] wv, _ in
                DispatchQueue.main.async {
                    self?.controller.currentURL = wv.url
                }
            }
        }

        @objc func handleRefresh(_ sender: UIRefreshControl) {
            controller.reload()
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) {
                sender.endRefreshing()
            }
        }

        func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
            guard message.name == "dsmBridge",
                  let body = message.body as? [String: Any],
                  let action = body["action"] as? String else {
                return
            }
            DispatchQueue.main.async {
                if action == "openSearch" {
                    self.controller.onOpenSearchRequested?()
                } else if action == "startVoiceSearch" {
                    self.controller.onVoiceSearchRequested?()
                }
            }
        }

        func webView(
            _ webView: WKWebView,
            decidePolicyFor navigationAction: WKNavigationAction,
            decisionHandler: @escaping (WKNavigationActionPolicy) -> Void
        ) {
            guard let url = navigationAction.request.url else {
                decisionHandler(.allow)
                return
            }

            let scheme = (url.scheme ?? "").lowercased()
            // Block youtube:// app-redirect deep links so user stays inside DSM YouTube
            if scheme == "youtube" || scheme == "vnd.youtube" {
                decisionHandler(.cancel)
                return
            }

            if scheme == "http" || scheme == "https" {
                let host = (url.host ?? "").lowercased()
                let isInternal = host.hasSuffix("youtube.com") ||
                    host.hasSuffix("youtu.be") ||
                    host.hasSuffix("accounts.google.com") ||
                    (host.hasSuffix("google.com") && url.path.hasPrefix("/ServiceLogin")) ||
                    host.hasSuffix("gstatic.com") ||
                    host.hasSuffix("googleusercontent.com")

                if isInternal || navigationAction.targetFrame?.isMainFrame == false {
                    decisionHandler(.allow)
                } else {
                    UIApplication.shared.open(url)
                    decisionHandler(.cancel)
                }
                return
            }

            decisionHandler(.allow)
        }

        func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
            webView.scrollView.refreshControl?.endRefreshing()
            webView.evaluateJavaScript(YouTubeAdBlocker.adBlockJS, completionHandler: nil)
        }

        func webView(
            _ webView: WKWebView,
            createWebViewWith configuration: WKWebViewConfiguration,
            for navigationAction: WKNavigationAction,
            windowFeatures: WKWindowFeatures
        ) -> WKWebView? {
            if navigationAction.targetFrame == nil, let url = navigationAction.request.url {
                webView.load(URLRequest(url: url))
            }
            return nil
        }
    }
}
