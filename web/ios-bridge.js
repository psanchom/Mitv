/* Puente iOS. Se inyecta en document-start (antes que avplay-shim.js).
   Crea window.AndroidAV con la misma API que el AvBridge.kt de Android, pero sobre WKWebView:
     JS -> nativo : webkit.messageHandlers.av.postMessage({m, a})
     nativo -> JS : window.__av.* (callbacks del reproductor) y window.__iosState (cache de getTime/getState...)
   Además reenvía las peticiones XHR http(s) por el esquema local miiptv://app/__p (sin CORS ni contenido mixto). */
(function () {
  /* Al recargar, WKWebView vuelve a inyectar el snapshot de __iosStore del arranque.
     La copia viva se guarda en sessionStorage antes de cada recarga, así que gana aquí. */
  try {
    var live = window.sessionStorage && window.sessionStorage.getItem('__iosStoreLive');
    if (live !== null && live !== undefined && live !== '') window.__iosStore = live;
  } catch (e) {}

  var H = window.webkit && window.webkit.messageHandlers && window.webkit.messageHandlers.av;
  if (!H) return;

  function send(m, a) { try { H.postMessage({ m: m, a: a || [] }); } catch (e) {} }
  function S() { return window.__iosState || { pos: 0, dur: 0, st: 'NONE', tracks: '[]' }; }

  window.__iosState = { pos: 0, dur: 0, st: 'NONE', tracks: '[]' };

  window.AndroidAV = {
    open: function (u) { send('open', [String(u)]); },
    close: function () { send('close'); },
    stop: function () { send('stop'); },
    prepare: function () { send('prepare'); },
    play: function () { send('play'); },
    pause: function () { send('pause'); },
    seekTo: function (ms) { send('seekTo', [+ms || 0]); },
    jump: function (ms) { send('jump', [+ms || 0]); },
    getTime: function () { return S().pos; },
    getDuration: function () { return S().dur; },
    getState: function () { return S().st; },
    tracks: function () { return S().tracks; },
    setRect: function (x, y, w, h, cssW) { send('setRect', [+x, +y, +w, +h, +cssW]); },
    setDisplayMethod: function (m) { send('setDisplayMethod', [String(m)]); },
    setSilentSubtitle: function (b) { send('setSilentSubtitle', [!!b]); },
    selectTrack: function (t, i) { send('selectTrack', [String(t), i | 0]); },
    setRate: function (r) { send('setRate', [+r || 1]); },

    exit: function () { send('exit'); },
    isTv: function () { return false; },
    ime: function () { /* el teclado de iOS aparece solo al tocar un campo de texto */ },
    readStore: function () { var s = window.__iosStore; return (s === undefined || s === '') ? null : s; },
    writeStore: function (s) {
      s = String(s);
      window.__iosStore = s;
      try { if (window.sessionStorage) window.sessionStorage.setItem('__iosStoreLive', s); } catch (e) {}
      send('writeStore', [s]);
    }
  };

  /* --- Red: XHR a servidores IPTV / Firebase / ntfy pasa por el proxy nativo --- */
  var XO = XMLHttpRequest.prototype.open;
  var XS = XMLHttpRequest.prototype.send;
  var XH = XMLHttpRequest.prototype.setRequestHeader;
  XMLHttpRequest.prototype.open = function (m, u) {
    var a = Array.prototype.slice.call(arguments);
    try {
      if (/^https?:\/\//i.test(String(u))) {
        a[1] = 'miiptv://app/__p?u=' + encodeURIComponent(String(u));
        this.__px = 1;
      }
    } catch (e) {}
    return XO.apply(this, a);
  };
  XMLHttpRequest.prototype.send = function (b) {
    try {
      /* Algunos WKWebView no entregan el cuerpo de un POST al manejador nativo: los cuerpos pequeños
         (p. ej. avisos de ntfy) viajan además en una cabecera, que sí llega siempre. */
      if (this.__px && typeof b === 'string' && b.length > 0 && b.length < 6000) {
        XH.call(this, 'X-Miiptv-Body', btoa(unescape(encodeURIComponent(b))));
      }
    } catch (e) {}
    return XS.apply(this, arguments);
  };

  /* --- Táctil: sin menú de pulsación larga, sin selección, sin zoom por doble toque --- */
  document.addEventListener('DOMContentLoaded', function () {
    var st = document.createElement('style');
    st.textContent = 'html,body{-webkit-touch-callout:none;-webkit-tap-highlight-color:transparent;touch-action:manipulation;overscroll-behavior:none}' +
      'body,div,span,canvas{-webkit-user-select:none;user-select:none}input,textarea{-webkit-user-select:text;user-select:text}';
    (document.head || document.documentElement).appendChild(st);
  });
})();
