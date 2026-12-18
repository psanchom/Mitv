import Foundation
import WebKit

/// Sirve la web desde miiptv://app/... (carpeta `web` del paquete) y hace de proxy para las
/// peticiones a servidores IPTV: miiptv://app/__p?u=<url codificada>.
/// Así el JS (que hace XHR a otros orígenes sin CORS y a http desde una página "segura") funciona igual
/// que dentro del WebView de Android con permisos de archivo universales.
final class AppSchemeHandler: NSObject, WKURLSchemeHandler, URLSessionDataDelegate {

    private final class Job {
        let task: WKURLSchemeTask
        var dataTask: URLSessionDataTask?
        var active = true            // solo se lee/escribe en el hilo principal
        var gotResponse = false      // ya se envió la cabecera a WebKit (hilo principal)
        init(_ task: WKURLSchemeTask) { self.task = task }
    }

    private let lock = NSLock()
    private var bySchemeTask: [ObjectIdentifier: Job] = [:]
    private var byTaskId: [Int: Job] = [:]

    private lazy var session: URLSession = {
        let cfg = URLSessionConfiguration.default
        cfg.requestCachePolicy = .reloadIgnoringLocalCacheData
        cfg.urlCache = nil
        cfg.timeoutIntervalForRequest = 120
        return URLSession(configuration: cfg, delegate: self, delegateQueue: nil)
    }()

    // MARK: - WKURLSchemeHandler

    func webView(_ webView: WKWebView, start urlSchemeTask: WKURLSchemeTask) {
        guard let url = urlSchemeTask.request.url else {
            urlSchemeTask.didFailWithError(URLError(.badURL))
            return
        }
        if url.path == "/__p" {
            proxy(urlSchemeTask, url)
        } else {
            serveFile(urlSchemeTask, url)
        }
    }

    func webView(_ webView: WKWebView, stop urlSchemeTask: WKURLSchemeTask) {
        lock.lock()
        let job = bySchemeTask.removeValue(forKey: ObjectIdentifier(urlSchemeTask))
        if let id = job?.dataTask?.taskIdentifier { byTaskId.removeValue(forKey: id) }
        lock.unlock()
        job?.active = false
        job?.dataTask?.cancel()
    }

    // MARK: - Ficheros locales

    private func serveFile(_ task: WKURLSchemeTask, _ url: URL) {
        var rel = url.path
        if rel.isEmpty || rel == "/" { rel = "/index.html" }
        guard !rel.contains(".."),
              let base = Bundle.main.resourceURL?.appendingPathComponent("web", isDirectory: true) else {
            respond(task, url: url, status: 400)
            return
        }
        let fileURL = base.appendingPathComponent(String(rel.dropFirst()))
        guard let data = try? Data(contentsOf: fileURL) else {
            respond(task, url: url, status: 404)
            return
        }
        respond(task, url: url, status: 200, body: data, contentType: Self.mime(fileURL.pathExtension))
    }

    private func respond(_ task: WKURLSchemeTask, url: URL, status: Int,
                         body: Data = Data(), contentType: String = "text/plain; charset=utf-8") {
        let headers = [
            "Content-Type": contentType,
            "Content-Length": "\(body.count)",
            "Access-Control-Allow-Origin": "*",
            "Access-Control-Allow-Methods": "GET, POST, PUT, PATCH, DELETE, OPTIONS",
            "Access-Control-Allow-Headers": "*",
            "Cache-Control": "no-cache"
        ]
        guard let resp = HTTPURLResponse(url: url, statusCode: status, httpVersion: "HTTP/1.1",
                                         headerFields: headers) else {
            task.didFailWithError(URLError(.unknown))
            return
        }
        task.didReceive(resp)
        if !body.isEmpty { task.didReceive(body) }
        task.didFinish()
    }

    private static func mime(_ ext: String) -> String {
        switch ext.lowercased() {
        case "html", "htm": return "text/html; charset=utf-8"
        case "js": return "application/javascript; charset=utf-8"
        case "css": return "text/css; charset=utf-8"
        case "json": return "application/json; charset=utf-8"
        case "png": return "image/png"
        case "jpg", "jpeg": return "image/jpeg"
        case "gif": return "image/gif"
        case "webp": return "image/webp"
        case "svg": return "image/svg+xml"
        case "ico": return "image/x-icon"
        case "woff": return "font/woff"
        case "woff2": return "font/woff2"
        case "ttf": return "font/ttf"
        default: return "application/octet-stream"
        }
    }

    // MARK: - Proxy de red

    private func proxy(_ task: WKURLSchemeTask, _ url: URL) {
        let req = task.request
        let method = req.httpMethod ?? "GET"

        if method == "OPTIONS" {          // por si WebKit considerase la petición de otro origen
            respond(task, url: url, status: 204)
            return
        }
        guard let items = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems,
              let u = items.first(where: { $0.name == "u" })?.value,
              let target = URL(string: u),
              let scheme = target.scheme?.lowercased(), scheme == "http" || scheme == "https" else {
            respond(task, url: url, status: 400)
            return
        }

        var r = URLRequest(url: target)
        r.httpMethod = method
        r.timeoutInterval = 120
        r.cachePolicy = .reloadIgnoringLocalCacheData

        r.setValue(Self.browserUA, forHTTPHeaderField: "User-Agent")
        var bodyFromHeader: Data?
        for (k, v) in req.allHTTPHeaderFields ?? [:] {
            switch k.lowercased() {
            case "host", "origin", "referer", "content-length", "accept-encoding", "connection":
                continue
            case "x-miiptv-body":
                bodyFromHeader = Data(base64Encoded: v)
            default:
                r.setValue(v, forHTTPHeaderField: k)
            }
        }
        if let b = bodyFromHeader {
            r.httpBody = b
        } else if let b = req.httpBody {
            r.httpBody = b
        } else if let s = req.httpBodyStream {
            r.httpBody = Self.readAll(s)
        }

        let job = Job(task)
        let dt = session.dataTask(with: r)
        job.dataTask = dt
        lock.lock()
        bySchemeTask[ObjectIdentifier(task)] = job
        byTaskId[dt.taskIdentifier] = job
        lock.unlock()
        dt.resume()
    }

    private static let browserUA = "Mozilla/5.0 (iPhone; CPU iPhone OS 17_0 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/17.0 Mobile/15E148 Safari/604.1"

    private static func readAll(_ stream: InputStream) -> Data {
        var data = Data()
        stream.open()
        defer { stream.close() }
        var buf = [UInt8](repeating: 0, count: 65_536)
        while stream.hasBytesAvailable {
            let n = stream.read(&buf, maxLength: buf.count)
            if n <= 0 { break }
            data.append(buf, count: n)
        }
        return data
    }

    private func job(for task: URLSessionTask) -> Job? {
        lock.lock(); defer { lock.unlock() }
        return byTaskId[task.taskIdentifier]
    }

    private func takeJob(_ task: URLSessionTask) -> Job? {
        lock.lock(); defer { lock.unlock() }
        guard let job = byTaskId.removeValue(forKey: task.taskIdentifier) else { return nil }
        bySchemeTask.removeValue(forKey: ObjectIdentifier(job.task))
        return job
    }

    // MARK: - Certificados
    /// Muchos servidores IPTV usan certificados autofirmados, caducados o de otro dominio. Se aceptan
    /// para esos servidores, pero NO para Firebase ni ntfy (copias en la nube), que siguen validándose.
    func urlSession(_ session: URLSession, didReceive challenge: URLAuthenticationChallenge,
                    completionHandler: @escaping (URLSession.AuthChallengeDisposition, URLCredential?) -> Void) {
        let ps = challenge.protectionSpace
        if ps.authenticationMethod == NSURLAuthenticationMethodServerTrust, let trust = ps.serverTrust {
            let h = ps.host.lowercased()
            let strict = h.hasSuffix("firebaseio.com") || h.hasSuffix("googleapis.com")
                || h.hasSuffix("firebasedatabase.app") || h == "ntfy.sh" || h.hasSuffix(".ntfy.sh")
            if !strict {
                completionHandler(.useCredential, URLCredential(trust: trust))
                return
            }
        }
        completionHandler(.performDefaultHandling, nil)
    }

    // MARK: - URLSessionDataDelegate (hilo de fondo; hacia WebKit siempre por el principal)

    func urlSession(_ session: URLSession, dataTask: URLSessionDataTask,
                    didReceive response: URLResponse,
                    completionHandler: @escaping (URLSession.ResponseDisposition) -> Void) {
        guard let job = job(for: dataTask), let http = response as? HTTPURLResponse else {
            completionHandler(.cancel)
            return
        }
        var headers = ["Access-Control-Allow-Origin": "*", "Cache-Control": "no-store"]
        if let ct = http.value(forHTTPHeaderField: "Content-Type") { headers["Content-Type"] = ct }
        // v2.5: la copia en la nube usa ETag (If-Match / If-None-Match) para no pisar cambios de otro aparato
        if let et = http.value(forHTTPHeaderField: "ETag") {
            headers["ETag"] = et
            headers["Access-Control-Expose-Headers"] = "ETag"
        }
        let status = http.statusCode
        DispatchQueue.main.async {
            guard job.active, let url = job.task.request.url,
                  let resp = HTTPURLResponse(url: url, statusCode: status, httpVersion: "HTTP/1.1",
                                             headerFields: headers) else { return }
            job.gotResponse = true
            job.task.didReceive(resp)
        }
        completionHandler(.allow)
    }

    func urlSession(_ session: URLSession, dataTask: URLSessionDataTask, didReceive data: Data) {
        guard let job = job(for: dataTask) else { return }
        DispatchQueue.main.async {
            if job.active { job.task.didReceive(data) }
        }
    }

    func urlSession(_ session: URLSession, task: URLSessionTask, didCompleteWithError error: Error?) {
        guard let job = takeJob(task) else { return }
        DispatchQueue.main.async {
            guard job.active else { return }
            job.active = false
            if let e = error {
                if !job.gotResponse, let url = job.task.request.url {
                    // El JS recibe HTTP 599 con el motivo real (código y texto) y lo muestra en pantalla.
                    let ns = e as NSError
                    let info = Bundle.main.infoDictionary
                    let ats = (info?["NSAppTransportSecurity"] as? [String: Any]).map { "\($0)" } ?? "AUSENTE"
                    let build = (info?["CFBundleVersion"] as? String) ?? "?"
                    let msg = "\(ns.domain) \(ns.code): \(ns.localizedDescription) [build \(build) · ATS: \(ats)]"
                    self.respond(job.task, url: url, status: 599, body: Data(msg.utf8))
                } else {
                    job.task.didFailWithError(e)
                }
            } else { job.task.didFinish() }
        }
    }
}
