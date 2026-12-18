/* Emula webapis.avplay y las pocas APIs de Tizen que usa index.html, apoyándose en el puente nativo.
   Debe cargarse ANTES del script principal (éste decide useAV al arrancar).
   Si no existe window.AndroidAV (p. ej. en un navegador de escritorio) no hace nada y la app usa <video>. */
(function () {
  var A = window.AndroidAV;
  if (!A) return;

  var L = {}, okCb = null, errCb = null;

  // Kotlin -> JS
  window.__av = {
    _cb: function (n) { try { if (L[n]) L[n].apply(null, [].slice.call(arguments, 1)); } catch (e) {} },
    _prep: function () { var f = okCb; okCb = errCb = null; if (f) try { f(); } catch (e) {} },
    _perr: function () { var f = errCb; okCb = errCb = null; if (f) try { f(); } catch (e) {} },
    _sub: function (t) { if (L.onsubtitlechange) try { L.onsubtitlechange(t ? 60000 : 0, t); } catch (e) {} }
  };

  // Teclas del mando que Android no entrega al WebView (atrás, multimedia, colores...)
  window.__avKey = function (code) {
    function mk(type) {
      var e = new KeyboardEvent(type, { bubbles: true, cancelable: true });
      try {
        Object.defineProperty(e, 'keyCode', { get: function () { return code; } });
        Object.defineProperty(e, 'which', { get: function () { return code; } });
      } catch (x) {}
      return e;
    }
    document.dispatchEvent(mk('keydown'));
    setTimeout(function () { document.dispatchEvent(mk('keyup')); }, 60);
  };

  // Teclado del sistema (solo tablet/móvil)
  window.__ime = function (show) { try { if (A.ime) A.ime(!!show); } catch (e) {} };

  function later(f) { if (f) setTimeout(f, 50); }

  window.webapis = window.webapis || {};
  window.webapis.avplay = {
    open: function (u) { A.open(String(u)); },
    close: function () { A.close(); },
    stop: function () { A.stop(); },
    prepareAsync: function (ok, err) { okCb = ok || null; errCb = err || null; A.prepare(); },
    play: function () { A.play(); },
    pause: function () { A.pause(); },
    seekTo: function (ms, ok) { A.seekTo(Math.round(ms)); later(ok); },
    jumpForward: function (ms, ok) { A.jump(Math.round(ms)); later(ok); },
    jumpBackward: function (ms, ok) { A.jump(-Math.round(ms)); later(ok); },
    getCurrentTime: function () { return A.getTime(); },
    getDuration: function () { return A.getDuration(); },
    getState: function () { return String(A.getState()); },
    setListener: function (l) { L = l || {}; },
    setSilentSubtitle: function (b) { A.setSilentSubtitle(!!b); },
    setDisplayMethod: function (m) { A.setDisplayMethod(String(m)); },
    setDisplayRect: function (x, y, w, h) {
      // misma escala que fit() en index.html (en tablet/móvil el lienzo no es 1920x1080)
      var s = window.__avScale || Math.min(innerWidth / 1920, innerHeight / 1080) || 1;
      A.setRect(x * s, y * s, w * s, h * s, innerWidth);
    },
    getTotalTrackInfo: function () { try { return JSON.parse(A.tracks()); } catch (e) { return []; } },
    setSelectTrack: function (t, i) { A.selectTrack(String(t), i | 0); }
  };

  // v2.5: velocidad (Android e iOS) e imagen en imagen (solo Android). Solo se exponen si el nativo las tiene,
  // así la web sabe qué botones mostrar (Samsung no las tiene y no los muestra).
  if (A.setRate) window.webapis.avplay.setPlaybackRate = function (r) { try { A.setRate(+r || 1); } catch (e) {} };
  if (A.enterPip) {
    window.webapis.avplay.enterPip = function () { try { A.enterPip(); } catch (e) {} };
    window.webapis.avplay.setPipAuto = function (b) { try { A.setPipAuto(!!b); } catch (e) {} };
  }

  window.tizen = window.tizen || {};
  window.tizen.application = {
    getCurrentApplication: function () { return { exit: function () { A.exit(); } }; }
  };
  window.tizen.tvinputdevice = { registerKey: function () {} };
  window.tizen.filesystem = {
    openFile: function (path, mode) {
      if (mode === 'r') {
        var t = A.readStore();
        if (t === null || t === '') throw new Error('no file');
        return { readString: function () { return t; }, close: function () {} };
      }
      return { writeString: function (s) { A.writeStore(String(s)); }, close: function () {} };
    }
  };
})();
