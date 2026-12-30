import Presentation
import SwiftUI
import WebKit

/// The system's web view under the server's own pages: the one thing of
/// that page SwiftUI has no way to do on the systems the app runs on.
///
/// **It decides nothing.** Who answers, and every address a page or a
/// link asks for, is put to the model, and what the model did not take is
/// not opened. What is set here is what a server's pages have no use for:
/// they run no script, so none is run; the web view asks nobody whether an
/// address is a harmful one, since the one it opens is held to the
/// server's key; and what the pages keep (the owner's sign-in) is in a
/// store that is that server's alone.
struct ServerPagesWeb: UIViewRepresentable {
    let model: ServerPagesModel
    /// The model's two counts, read by the page that draws this: the web
    /// view is told when either moved.
    let asked: Int
    let reloads: Int

    func makeCoordinator() -> Asking { Asking(model: model) }

    func makeUIView(context: Context) -> WKWebView {
        let configuration = WKWebViewConfiguration()
        configuration.websiteDataStore = WKWebsiteDataStore(forIdentifier: model.pages.store)
        configuration.defaultWebpagePreferences.allowsContentJavaScript = false
        configuration.preferences.isFraudulentWebsiteWarningEnabled = false
        let web = WKWebView(frame: .zero, configuration: configuration)
        web.navigationDelegate = context.coordinator
        web.uiDelegate = context.coordinator
        web.customUserAgent = ThisApp.userAgent
        web.accessibilityIdentifier = "server.pages.web"
        // Until a page is drawn the app's own ground shows, and not white.
        web.isOpaque = false
        web.backgroundColor = .clear
        web.scrollView.backgroundColor = .clear
        context.coordinator.follow(asked: asked, reloads: reloads, in: web)
        return web
    }

    func updateUIView(_ web: WKWebView, context: Context) {
        context.coordinator.follow(asked: asked, reloads: reloads, in: web)
    }

    /// What the web view asks, handed on to the model.
    final class Asking: NSObject, WKNavigationDelegate, WKUIDelegate {
        private let model: ServerPagesModel
        private var asked: Int?
        private var reloads = 0

        init(model: ServerPagesModel) {
            self.model = model
        }

        /// The first page when it was asked for, the page that shows when
        /// that one was.
        func follow(asked: Int, reloads: Int, in web: WKWebView) {
            if self.asked != asked {
                (self.asked, self.reloads) = (asked, reloads)
                web.load(URLRequest(url: model.pages.address))
            } else if self.reloads != reloads {
                self.reloads = reloads
                if web.url == nil { web.load(URLRequest(url: model.pages.address)) } else { web.reload() }
            }
        }

        // Before anything is sent to whoever answers.
        func webView(_ webView: WKWebView, didReceive challenge: URLAuthenticationChallenge,
                     completionHandler: @escaping @MainActor (URLSession.AuthChallengeDisposition, URLCredential?) -> Void) {
            guard challenge.protectionSpace.authenticationMethod == NSURLAuthenticationMethodServerTrust,
                  let shown = challenge.protectionSpace.serverTrust else {
                return completionHandler(.performDefaultHandling, nil)
            }
            switch model.judge(shown) {
            case .theServer: completionHandler(.useCredential, URLCredential(trust: shown))
            case .another: completionHandler(.cancelAuthenticationChallenge, nil)
            case .theSystems: completionHandler(.performDefaultHandling, nil)
            }
        }

        func webView(_ webView: WKWebView, decidePolicyFor action: WKNavigationAction,
                     decisionHandler: @escaping @MainActor (WKNavigationActionPolicy) -> Void) {
            decisionHandler(model.opensHere(action.request.url, pressed: action.navigationType == .linkActivated) ? .allow : .cancel)
        }

        // A link that asks for a window of its own gets none: what is the
        // server's is opened where the pages are.
        func webView(_ webView: WKWebView, createWebViewWith configuration: WKWebViewConfiguration, for action: WKNavigationAction,
                     windowFeatures: WKWindowFeatures) -> WKWebView? {
            if model.opensHere(action.request.url, pressed: false) { webView.load(action.request) }
            return nil
        }

        func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
            model.came(at: webView.url)
        }

        func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: any Error) {
            model.failed(givenUp: Self.wasGivenUp(error))
        }

        func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: any Error) {
            model.failed(givenUp: Self.wasGivenUp(error))
        }

        func webViewWebContentProcessDidTerminate(_ webView: WKWebView) {
            model.failed(givenUp: false)
        }

        /// The system's word for an asking that was ended, and not by who
        /// was asked.
        private static func wasGivenUp(_ error: any Error) -> Bool {
            (error as NSError).domain == NSURLErrorDomain && (error as NSError).code == NSURLErrorCancelled
        }
    }
}
