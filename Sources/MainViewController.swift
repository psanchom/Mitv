import UIKit
import WebKit
import AVFoundation

/// Capa inferior: vista de vídeo (VLC). Capa superior: WKWebView transparente con tu index.html.
/// Es el mismo esquema que en Android (PlayerView debajo de un WebView transparente).
final class MainViewController: UIViewController, WKNavigationDelegate {

    private var web: WKWebView!
    private let host = UIView()          // contenedor del vídeo (se coloca con setRect)
    private var bridge: AvBridge!
    private var observers: [NSObjectProtocol] = []

    override var prefersStatusBarHidden: Bool { true }
    override var prefersHomeIndicatorAutoHidden: Bool { true }
    override var supportedInterfaceOrientations: UIInterfaceOrientationMask { .landscape }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .black
        UIApplication.shared.isIdleTimerDisabled = true      // pantalla siempre encendida

        let session = AVAudioSession.sharedInstance()
        try? session.setCategory(.playback, mode: .moviePlayback)
        try? session.setActive(true)

        host.backgroundColor = .black
        host.clipsToBounds = true
        host.isHidden = true
        view.addSubview(host)

        let conf = WKWebViewConfiguration()
        conf.setURLSchemeHandler(AppSchemeHandler(), forURLScheme: "miiptv")
        conf.allowsInlineMediaPlayback = true
        conf.mediaTypesRequiringUserActionForPlayback = []

        let ucc = conf.userContentController
        ucc.addUserScript(WKUserScript(source: Self.storeScriptSource(),
                                       injectionTime: .atDocumentStart, forMainFrameOnly: true))
        if let u = Bundle.main.url(forResource: "ios-bridge", withExtension: "js", subdirectory: "web"),
           let js = try? String(contentsOf: u, encoding: .utf8) {
            ucc.addUserScript(WKUserScript(source: js, injectionTime: .atDocumentStart, forMainFrameOnly: true))
        }

        web = WKWebView(frame: view.bounds, configuration: conf)
        web.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        web.isOpaque = false
        web.backgroundColor = .clear
        web.scrollView.backgroundColor = .clear
        web.scrollView.isScrollEnabled = false
        web.scrollView.bounces = false
        web.scrollView.contentInsetAdjustmentBehavior = .never
        web.scrollView.pinchGestureRecognizer?.isEnabled = false
        web.allowsLinkPreview = false
        web.navigationDelegate = self
        view.addSubview(web)

        bridge = AvBridge(web: web, host: host)
        ucc.add(WeakScriptHandler(bridge), name: "av")

        let nc = NotificationCenter.default
        observers.append(nc.addObserver(forName: UIApplication.didEnterBackgroundNotification,
                                        object: nil, queue: .main) { [weak self] _ in
            self?.bridge.pauseForBackground()
        })
        observers.append(nc.addObserver(forName: AVAudioSession.interruptionNotification,
                                        object: nil, queue: .main) { [weak self] n in
            if let v = n.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt,
               v == AVAudioSession.InterruptionType.began.rawValue {
                self?.bridge.pauseForBackground()
            }
        })

        if let url = URL(string: "miiptv://app/index.html") {
            web.load(URLRequest(url: url))
        }
    }

    deinit {
        observers.forEach { NotificationCenter.default.removeObserver($0) }
    }

    /// Copia de seguridad de los perfiles: se lee al arrancar y se inyecta como window.__iosStore.
    private static func storeScriptSource() -> String {
        var literal = "null"
        if let s = try? String(contentsOf: AvBridge.storeURL, encoding: .utf8),
           let data = try? JSONSerialization.data(withJSONObject: [s], options: []),
           let arr = String(data: data, encoding: .utf8) {
            literal = "(" + arr + ")[0]"
        }
        return "window.__iosStore=\(literal);"
    }

    // Solo se permite navegar por los ficheros locales de la app
    func webView(_ webView: WKWebView,
                 decidePolicyFor navigationAction: WKNavigationAction,
                 decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
        let scheme = navigationAction.request.url?.scheme?.lowercased() ?? ""
        decisionHandler((scheme == "miiptv" || scheme == "about") ? .allow : .cancel)
    }
}

/// Evita el ciclo de retención WKUserContentController -> manejador -> WebView.
final class WeakScriptHandler: NSObject, WKScriptMessageHandler {
    private weak var target: AvBridge?
    init(_ target: AvBridge) { self.target = target }
    func userContentController(_ userContentController: WKUserContentController,
                               didReceive message: WKScriptMessage) {
        target?.receive(message.body)
    }
}
