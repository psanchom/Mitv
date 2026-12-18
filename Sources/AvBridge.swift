import UIKit
import WebKit
import MobileVLCKit

/// Equivalente a webapis.avplay de Tizen (y al AvBridge.kt de Android) sobre MobileVLCKit.
///  - JS -> nativo: mensajes {m, a} que llegan a `receive(_:)` (siempre en el hilo principal y en orden).
///  - Los getters síncronos (getTime/getDuration/getState) los lee el JS de una caché (window.__iosState)
///    que este objeto actualiza cada 250 ms y en cada evento importante.
///  - Nativo -> JS: window.__av.* (definido en avplay-shim.js).
final class AvBridge: NSObject, VLCMediaPlayerDelegate {

    // Algunos paneles IPTV rechazan el user-agent por defecto
    private static let userAgent = "VLC/3.0.20 LibVLC/3.0.20"

    static var storeURL: URL {
        let dir = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        return dir.appendingPathComponent("iptv_store.json")
    }

    private weak var web: WKWebView?
    private let host: UIView

    private var player: VLCMediaPlayer?
    private var videoView: UIView?
    private var url: String?
    private var prepared = false
    private var wantPlay = false
    private var textDisabled = true
    private var sawOpening = false     // VLC ya ha empezado a abrir el stream
    private var ended = false          // VLC ha llegado al final normal
    private var displayMode = "PLAYER_DISPLAY_MODE_LETTER_BOX"
    private var rate: Float = 1        // velocidad de reproducción elegida

    private var pos = 0
    private var dur = 0
    private var st = "NONE"
    private var tracksJson = "[]"
    private var trackSig = ""
    private var audioMap: [Int32] = []
    private var textMap: [Int32] = []
    private var lastPushed = ""

    private var ticker: Timer?
    private var prepTimeout: Timer?

    init(web: WKWebView, host: UIView) {
        self.web = web
        self.host = host
        super.init()
    }

    deinit {
        ticker?.invalidate()
        prepTimeout?.invalidate()
    }

    // MARK: - Entrada desde JS

    func receive(_ body: Any) {
        guard let d = body as? [String: Any], let m = d["m"] as? String else { return }
        let a = d["a"] as? [Any] ?? []

        func num(_ i: Int) -> Double { i < a.count ? ((a[i] as? NSNumber)?.doubleValue ?? 0) : 0 }
        func str(_ i: Int) -> String { i < a.count ? ((a[i] as? String) ?? "") : "" }
        func flag(_ i: Int) -> Bool { i < a.count ? ((a[i] as? NSNumber)?.boolValue ?? false) : false }

        switch m {
        case "open": openURL(str(0))
        case "prepare": prepare()
        case "play": play()
        case "pause": pause()
        case "stop": stopPlayback()
        case "close": closePlayback()
        case "seekTo": seek(Int(num(0)))
        case "jump": seek(currentPos() + Int(num(0)))
        case "setRect": setRect(x: num(0), y: num(1), w: num(2), h: num(3), cssWidth: num(4))
        case "setDisplayMethod": displayMode = str(0); applyDisplay()
        case "setSilentSubtitle": setSilentSubtitle(flag(0))
        case "selectTrack": selectTrack(type: str(0), index: Int(num(1)))
        case "setRate": setRate(num(0))

        case "writeStore": writeStore(str(0))
        case "exit":
            // la copia ya se ha guardado antes de pedir salir: pasa a segundo plano y cierra el proceso
            UIControl().sendAction(#selector(URLSessionTask.suspend), to: UIApplication.shared, for: nil)
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { exit(0) }
        default: break
        }
    }

    // MARK: - Reproductor

    private func openURL(_ u: String) {
        releasePlayer()
        url = u
        prepared = false
        wantPlay = false
        host.isHidden = false
        startTicker()
        refresh()
        pushState()
    }

    private func prepare() {

        guard let u = url, let target = URL(string: u) else {
            js("_perr()")
            return
        }
        releasePlayer()

        // Cada reproducción usa su propia vista y su propio VLCMediaPlayer: así los eventos y el
        // cierre del anterior no pueden pisar al nuevo.
        let v = UIView()
        v.backgroundColor = .black
        host.addSubview(v)
        videoView = v

        let p = VLCMediaPlayer()
        p.delegate = self
        p.drawable = v

        let media = VLCMedia(url: target)
        media.addOption(":http-user-agent=\(AvBridge.userAgent)")
        media.addOption(":network-caching=1500")
        p.media = media
        player = p

        prepared = false
        sawOpening = false
        ended = false
        wantPlay = true          // VLC no separa "preparar" de "reproducir": arranca y avisa al estar listo
        applyDisplay()
        p.play()
        armPrepTimeout()
    }

    private func play() {
        wantPlay = true

        if let p = player, !p.isPlaying { p.play() }
        refresh(); pushState()
    }

    private func pause() {
        wantPlay = false

        if let p = player, p.isPlaying { p.pause() }
        refresh(); pushState()
    }

    private func stopPlayback() {
        releasePlayer()
        prepared = false
        wantPlay = false
        refresh(); pushState()
    }

    private func closePlayback() {
        releasePlayer()
        url = nil
        prepared = false
        wantPlay = false
        host.isHidden = true
        ticker?.invalidate(); ticker = nil
        pos = 0; dur = 0; st = "NONE"; tracksJson = "[]"; trackSig = ""
        audioMap = []; textMap = []
        pushState()

    }

    func pauseForBackground() {

        wantPlay = false
        if let p = player, p.isPlaying { p.pause() }
        refresh(); pushState()
    }

    private func releasePlayer() {
        prepTimeout?.invalidate(); prepTimeout = nil
        guard let p = player else { return }
        player = nil
        p.delegate = nil
        p.stop()
        if let v = videoView {
            videoView = nil
            // se retira la vista un poco después, cuando VLC ya ha soltado el render
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) { v.removeFromSuperview() }
        }
    }

    private func armPrepTimeout() {
        prepTimeout?.invalidate()
        prepTimeout = Timer.scheduledTimer(withTimeInterval: 25, repeats: false) { [weak self] _ in
            guard let self = self, !self.prepared, self.player != nil else { return }
            self.js("_perr()")
        }
    }

    private func currentPos() -> Int {

        if let p = player {
            let t = Int(p.time.intValue)
            if t >= 0 { return t }
        }
        return pos
    }

    private func seek(_ ms: Int) {

        guard let p = player, p.isSeekable else { return }
        let t = max(0, ms)
        p.time = VLCTime(int: Int32(clamping: t))
        pos = t
        pushState()
    }

    // MARK: - Eventos de VLC

    func mediaPlayerStateChanged(_ aNotification: Notification!) {
        if let o = aNotification?.object as? VLCMediaPlayer, o !== player { return }
        guard let p = player else { return }
        switch p.state {
        case .opening, .buffering:
            sawOpening = true
            js("_cb('onbufferingstart')")
        case .playing:
            if !prepared {
                prepared = true
                if rate != 1 { p.rate = rate }

                prepTimeout?.invalidate(); prepTimeout = nil
                refresh(); pushState()
                js("_prep()")
            }
            js("_cb('onbufferingcomplete')")
        case .ended:
            ended = true
            js("_cb('onstreamcompleted')")
        case .error:
            reportError()
        case .stopped:
            // Tras un fin normal VLC también emite .stopped: no es un fallo.
            // Si se detiene solo antes de terminar (servidor que cierra, directo cortado), sí lo es.
            if !ended && (prepared || sawOpening) { reportError() }
        default:
            break
        }
    }

    private func reportError() {
        prepTimeout?.invalidate(); prepTimeout = nil
        js(prepared ? "_cb('onerror')" : "_perr()")
    }

    // MARK: - Estado, pistas y pantalla

    private func startTicker() {
        guard ticker == nil else { return }
        ticker = Timer.scheduledTimer(withTimeInterval: 0.25, repeats: true) { [weak self] _ in
            self?.refresh()
            self?.pushState()
        }
    }

    private func refresh() {
        guard url != nil else { st = "NONE"; return }

        guard let p = player else { st = "IDLE"; return }
        let t = Int(p.time.intValue)
        if t >= 0 { pos = t }
        var d = 0
        if p.isSeekable {
            d = max(0, Int(p.media?.length.intValue ?? 0))
        }
        dur = d
        st = !prepared ? "IDLE" : (wantPlay ? "PLAYING" : "PAUSED")
        if prepared { updateTracks(p) }
        applyDisplay()
    }

    private func updateTracks(_ p: VLCMediaPlayer) {
        let an = (p.audioTrackNames as? [String]) ?? []
        let ai = (p.audioTrackIndexes as? [NSNumber]) ?? []
        let sn = (p.videoSubTitlesNames as? [String]) ?? []
        let si = (p.videoSubTitlesIndexes as? [NSNumber]) ?? []
        let sig = an.joined(separator: "|") + "#" + sn.joined(separator: "|") + "#\(ai.count)/\(si.count)"
        if sig == trackSig { return }
        trackSig = sig

        var arr: [[String: Any]] = []
        var am: [Int32] = []
        var tm: [Int32] = []
        for (i, idx) in ai.enumerated() where idx.int32Value >= 0 && i < an.count {
            arr.append(["index": am.count, "type": "AUDIO", "extra_info": AvBridge.extraInfo(an[i])])
            am.append(idx.int32Value)
        }
        for (i, idx) in si.enumerated() where idx.int32Value >= 0 && i < sn.count {
            arr.append(["index": tm.count, "type": "TEXT", "extra_info": AvBridge.extraInfo(sn[i])])
            tm.append(idx.int32Value)
        }
        audioMap = am
        textMap = tm
        if let data = try? JSONSerialization.data(withJSONObject: arr),
           let s = String(data: data, encoding: .utf8) {
            tracksJson = s
        }
        // VLC puede activar solo una pista de subtítulos: si la app los tiene desactivados, se apagan
        if textDisabled && p.currentVideoSubTitleIndex != -1 {
            p.currentVideoSubTitleIndex = -1
        }
    }

    /// VLC da nombres tipo "Pista 1 - [Español]": se queda con lo que va entre corchetes.
    private static func extraInfo(_ name: String) -> String {
        var lang = name
        if let a = name.firstIndex(of: "["), let b = name.firstIndex(of: "]"), a < b {
            lang = String(name[name.index(after: a)..<b])
        }
        let obj: [String: Any] = ["language": lang]
        if let data = try? JSONSerialization.data(withJSONObject: obj),
           let s = String(data: data, encoding: .utf8) {
            return s
        }
        return "{}"
    }

    /// velocidad 0.25x a 4x (VLC conserva el tono). Se guarda y se reaplica cuando el stream arranca.
    private func setRate(_ r: Double) {
        let v = Float(min(4.0, max(0.25, r)))
        rate = v
        player?.rate = v
    }

    private func setSilentSubtitle(_ silent: Bool) {
        textDisabled = silent
        if silent, let p = player, p.currentVideoSubTitleIndex != -1 {
            p.currentVideoSubTitleIndex = -1
        }
    }

    private func selectTrack(type: String, index: Int) {
        guard let p = player, index >= 0 else { return }
        if type == "AUDIO" {
            if index < audioMap.count { p.currentAudioTrackIndex = audioMap[index] }
        } else {
            if index < textMap.count { p.currentVideoSubTitleIndex = textMap[index] }
        }
    }

    /// x, y, w, h en px CSS; cssWidth = window.innerWidth (para convertir a puntos reales).
    private func setRect(x: Double, y: Double, w: Double, h: Double, cssWidth: Double) {
        guard let web = web, cssWidth > 0, web.bounds.width > 0 else { return }
        let f = web.bounds.width / CGFloat(cssWidth)
        host.frame = CGRect(x: CGFloat(x) * f, y: CGFloat(y) * f,
                            width: CGFloat(w) * f, height: CGFloat(h) * f)
        applyDisplay()
    }

    /// Ajustar (estirar) / Proporción original / Zoom (recortar): VLC siempre dibuja "ajustado" y aquí
    /// se escala la vista de vídeo para estirarla o recortarla. `host` recorta lo que sobra.
    private func applyDisplay() {
        guard let v = videoView, let p = player else { return }
        let size = host.bounds.size
        guard size.width > 0, size.height > 0 else { return }

        v.bounds = CGRect(origin: .zero, size: size)
        v.center = CGPoint(x: size.width / 2, y: size.height / 2)

        var t = CGAffineTransform.identity
        let vs = p.videoSize
        if vs.width > 0, vs.height > 0 {
            let va = vs.width / vs.height
            let ha = size.width / size.height
            switch displayMode {
            case "PLAYER_DISPLAY_MODE_FULL_SCREEN":      // estirar hasta llenar
                if va > ha { t = CGAffineTransform(scaleX: 1, y: va / ha) }
                else { t = CGAffineTransform(scaleX: ha / va, y: 1) }
            case "PLAYER_DISPLAY_MODE_CROPPED_FULL":     // zoom: llena y recorta
                let s = max(va / ha, ha / va)
                t = CGAffineTransform(scaleX: s, y: s)
            default:
                break
            }
        }
        let c = v.transform
        if c.a != t.a || c.b != t.b || c.c != t.c || c.d != t.d || c.tx != t.tx || c.ty != t.ty { v.transform = t }
    }

    // MARK: - Hacia JS

    private func js(_ call: String) {
        web?.evaluateJavaScript("window.__av&&window.__av.\(call)", completionHandler: nil)
    }


    private func pushState() {
        let obj: [String: Any] = ["pos": pos, "dur": dur, "st": st, "tracks": tracksJson]
        guard let data = try? JSONSerialization.data(withJSONObject: obj),
              let s = String(data: data, encoding: .utf8), s != lastPushed else { return }
        lastPushed = s
        web?.evaluateJavaScript("window.__iosState=\(s);", completionHandler: nil)
    }

    // MARK: - Copia de seguridad (sustituto de tizen.filesystem)

    private func writeStore(_ s: String) {
        let url = AvBridge.storeURL
        try? FileManager.default.createDirectory(at: url.deletingLastPathComponent(),
                                                 withIntermediateDirectories: true)
        try? s.write(to: url, atomically: true, encoding: .utf8)
    }
}
