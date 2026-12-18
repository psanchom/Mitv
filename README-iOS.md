# Mi IPTV – iPhone / iPad
## v2.7 (sin Chromecast ni AirPlay)
- **Infantil → «🎞 Completar saga»** (zona de padres): dentro de una carpeta, o con una saga marcada en «📁 Carpetas», lista los títulos de la saga que aún no están en Infantil, con carátulas grandes, y deja añadir varios a la vez.
- «Completar saga» también está en **Favoritos** (adultos). Si no abres carpeta, pulsa el botón y toca la saga o el título: se elige **sin abrirla**. Funciona aunque solo haya un título: «🔎 Buscar otro título…» busca y añade (y lo enlaza a la saga). Lo que añadas entra en la carpeta de esa saga, no fuera.
- **Fin de película:** ya no se queda en «Reproducción finalizada». Vuelve al menú, y si la película tiene saga ofrece «▶ Ver siguiente» con cuenta atrás de 10 s; si no eliges nada, vuelve al menú.
- **Infantil:** «Menú Infantil», «Ordenar» y «Padres» están en la cabecera, junto a Sincronizar, Perfil e Inicio, siempre visibles. Los botones de padres («📁 Carpetas», «Orden», «🎞 Completar saga», renombrar, portada…) van en una segunda fila fija justo debajo, sin desplazarse con la lista.
- **Barras siempre visibles:** en Favoritos, Películas, Series, TV y MiTv, los botones de ordenar, carpetas, completar saga, deshacer, quitar de favoritos, etc. forman una barra fija en lo alto de la lista que no se va al desplazarte.

### Novedades que ya traía la 2.6
- **↩ Deshacer:** al borrar un grupo de MiTv, quitar un título de un grupo, vaciar favoritos o «Seguir viendo», o sacar/deshacer una carpeta, aparece arriba el botón «↩ Deshacer: …» (un nivel, durante 5 minutos).
- **🖼 Elegir portada:** en «📁 Carpetas», marca una carpeta y pulsa «Elegir portada» para escoger, con carátulas grandes, de qué título sale su carátula (o «Automática»).
- **Sagas:** la app trae una tabla de equivalencias (Vengadores = Avengers, El Hobbit = El Señor de los Anillos, Harry Potter, Star Wars, Jurassic Park/World…) que se usa para agrupar carpetas y para la fila **«🎞 También en la saga»** que sale en la ficha del título (toca uno para abrir su ficha y poder añadirlo a Infantil o Favoritos). Películas y series no se mezclan, y los dibujos tampoco con las de personas (se detecta por la categoría, el género y una lista de sagas animadas). Tampoco se mezclan idiomas (ES = castellano por defecto; LAT, EN, VOSE… van aparte), se ignoran las categorías ocultas y no se repite el mismo título con el mismo año. Si una saga no se detecta, «🔗 Enlazar saga…» busca otros títulos y deja marcar varios a la vez (con carátulas grandes) para enlazarlos a mano; «✂ Quitar enlaces» los deshace. La tabla es ampliable y no cubre todo.
- **Infantil:** «↕ Ordenar» ya no está detrás de «🔒 Padres». Al tocar otra vez un título cogido (o al soltarlo tras arrastrar) se quita la marca amarilla, y el título arrastrado se ve moviéndose mientras lo llevas (también las tarjetas con carátula).
- **Barra superior:** al cambiar el orden (Puntuación, A–Z…) la pantalla ya no se desplaza hacia un lado: la barra se ajusta al ancho y se bloquea el desplazamiento horizontal.

### v2.5
- **Arrastrar para ordenar:** en «↕ Ordenar» (TV, Películas, Series, Favoritos, Infantil y grupos de MiTv) se puede arrastrar un título al sitio de otro: con ratón, arrastrando; en táctil, manteniendo pulsado un momento y arrastrando (deslizar sin mantener sigue siendo desplazarse). Además siguen valiendo tocar-y-tocar y el mando (OK coge, flechas mueven, OK suelta).
- **MiTv:** el botón «↕ Ordenar canales» está ahora junto a «➕ Nuevo grupo» (si no hay ningún grupo elegido, avisa de que elijas uno).
- **Sincronización al elegir perfil:** al abrir la app con el selector de perfil, la sincronización se hace en esa pantalla (arriba se ve «☁ Sincronizando… / Al día»). Si trae cambios y todavía no has entrado a un perfil, la app se reinicia y vuelve al selector; si ya habías entrado, se reinicia dentro de tu perfil sin volver a pedirlo.
- **Carpetas de sagas (Infantil y Favoritos):** los títulos que comparten nombre (Toy Story, Toy Story 2, 3, 4…; con o sin año, calidad o subtítulo) se agrupan solos en una carpeta con la carátula de la primera y el número de títulos. Al abrirla se ven ordenados por entrega. Se agrupa con 2 o más títulos; los canales en directo no se agrupan.
- **Carpetas a mano:** botón «📁 Carpetas» → tocar para marcar títulos o carpetas → «Juntar en carpeta», «Añadir a carpeta…», «Sacar de su carpeta», «Renombrar» o «Deshacer carpeta» (lo deshecho no vuelve a agruparse solo). Las carpetas se sincronizan con el perfil.
- **Zona de padres en Infantil:** las herramientas (Ordenar, Carpetas, Orden) están detrás de «🔒 Padres», que pide el PIN de Control parental si está activado (si no hay PIN no protege nada). «🔒 Cerrar zona de padres» las oculta. En Infantil no hay categorías: se ordenan carpetas y títulos.
- **Orden en Infantil:** Lista, Añadidas, Puntuación, Año y A–Z, y además mover a mano.
- **Mover a mano en TV, Películas y Series** (también en «Todas») y en Favoritos: «↕ Ordenar». Con mando: OK coge, flechas mueven, OK suelta. En táctil: tocar un título para cogerlo y tocar otro sitio para ponerlo ahí. Si hay un orden elegido (Añadidas, A–Z…) o una búsqueda, mover a mano no está disponible.
- Esta compilacion no tiene boton de emitir, ni selector de Chromecast, ni AirPlay: el video siempre se reproduce en el iPhone/iPad.
- Se han borrado el SDK de Google Cast, el pod `google-cast-sdk`, el proxy HLS local y todos los call sites de emision.
- Conserva todas las mejoras de la base v2.9: sincronizacion por nubes, Infantil compartido, fuentes alternativas, velocidad y navegacion 2D.
- **Avisos:** los mensajes de la app estan en castellano.
- **Infantil arreglado:** las series Xtream se guardan con sus capitulos; las fichas antiguas se completan al abrir la lista en un perfil adulto.
- **Teclado sin atajos http/https:** se han quitado esos botones.
- **Controles del reproductor:** navegacion con flechas en las cuatro direcciones, tambien entre filas de botones.
- **Android:** corregido el error de compilacion de imagen en imagen.
- **Sin pisar cambios:** al subir, la app usa el ETag de Firebase (If-Match). Si otro aparato escribió mientras tanto, vuelve a leer, mezcla y sube de nuevo (hasta 5 intentos). Si el aparato no admite esas cabeceras, sigue como antes sin fallar.
- **Fallo de lectura ya no borra:** si no se puede leer la copia de la nube, se cancela la sincronización en vez de subir solo lo local.
- **Subida más rápida:** los cambios suben a los ~12 s (90 s mientras suena un vídeo) y, si una subida falla, se reintenta sola.
- **Al terminar un capítulo o salir de un vídeo/película/serie** se sube el progreso enseguida.
- **Al volver a la app** tras 1 minuto fuera, mira si hay novedades (antes eran 5 minutos).
- **Cada 10 minutos en el inicio** pregunta a la nube si hay algo nuevo con una petición condicional (casi sin datos) y solo entonces mezcla. Nunca durante un vídeo ni con una ventana abierta.
- **Indicador junto al reloj:** ☁ ✓ al día · ☁ ● cambios por subir · ☁ ⟳ sincronizando · ☁ ✕ error · ☁ ⏸ automática desactivada.
- **Fuente alternativa automática (todas las plataformas):** si un canal en directo falla 3 veces seguidas, prueba otro con el mismo nombre (HD, FHD, 4K, SD…), empezando por el de calidad más parecida, y lo avisa («🔁 Probando otra fuente»). Ignora etiquetas de calidad, «(2)», «#2», 1080p, fps, HEVC, etc., pero **conserva el prefijo de país** («ES|», «PT|»…) para no mezclar países; si un nombre tiene más de 8 «iguales» no se agrupa. En Ajustes → Rendimiento puedes activarla o desactivarla y ves cuántos canales de tu lista tienen varias fuentes.
- **Velocidad de reproducción** en películas y series (botón «🚀 Velocidad»). Vuelve a 1x al abrir otro vídeo.

## v2.1 (Infantil compartido de verdad)
- El perfil Infantil no usa frase de Firebase: lo que anadan los adultos se guarda en la copia comun y aparece en sus tres botones aunque el Infantil no tenga listas propias.
- Los titulos marcados como Infantil antes de esta version recuperan su ficha al sincronizar desde un perfil adulto.
- El progreso de peliculas y series se une capitulo a capitulo y gana el cambio mas reciente, con la misma frase o con frases distintas.
## v2.0 (nube por perfil y perfil Infantil compartido)
- Cada perfil puede tener su propia clave de copia. Si la deja vacÃ­a, usa la copia comÃºn; si dos perfiles ponen la misma clave, comparten todo.
- Listas, favoritos, progreso, visto, avisos y orden de categorÃ­as son de cada perfil (antes las listas eran comunes).
- El perfil Infantil se guarda en la copia comÃºn: lo que aÃ±adas desde cualquier perfil adulto aparece en Infantil, tenga ese perfil clave propia o no.
- La clave viaja con el perfil, asÃ­ que en otro aparato cada perfil recuerda la suya.

## v1.9 (botones en Infantil)
- «☁ Sincronizar» dentro de Infantil: sincroniza aunque «Sincronizar sola» esté en NO, igual que el botón del inicio. Si hay cambios, al recargar se vuelve a Infantil.
- «← Inicio» en la barra de Infantil del perfil normal: vuelve al menú principal sin cambiar de perfil. En el perfil infantil no aparece y sigue saliendo al selector de perfiles.
- Al desplazarse por una lista se cargan más títulos automáticamente. Se ha quitado el cuadro de ayuda de Películas/Series.

## v1.8 (menú más limpio y teclado con cursor)
- En el inicio quedan solo «Configuración», «Listas y EPG» y «Sincronizar». «Actualizar lista» se hace desde dentro de Listas y EPG, y «Pruebas» se abre desde Configuración.
- El teclado del mando salta entre filas con ▲/▼ y tiene «◀» y «▶» para mover el cursor por el texto: «⌫» borra un carácter y «Borrar todo» borra la frase entera.

## v1.7 (sincronización completa y pruebas)
- Los borrados también se sincronizan: quitar un favorito, perfil, lista o aviso en un aparato no lo devuelve el otro.
- Antes de subir se relee Firebase; si otro aparato escribió, se mezcla otra vez. Revisión visible en Ajustes → Copia en la nube.
- Exportar / importar copia cifrada (`.mitv`), traer la última copia con fecha desde Firebase y cambiar la clave sin perder datos (también se recifran las copias con fecha).
- Estado de sincronización visible y botón «🧪 Pruebas» que comprueba la mezcla de datos.
- Arreglo de listas: «Sincronizar» baja también las listas aunque hayas estado viendo vídeo o hayas sincronizado hace segundos.
- Búsqueda sin tildes y reproductor con reintentos crecientes y pistas de audio/subtítulos recordadas por canal.

## v1.6 (arreglos de sincronización)
- «☁ Sincronizar» sincroniza a mano aunque «Sincronizar sola» esté en **NO**.
- Ya no hay «Restaurar copia»: al sincronizar se mezclan los datos y los perfiles nuevos se añaden.
- «Sincronizar sola» ya no se apaga sola por una doble pulsación.
- Las horas de cambio se guardan también en el archivo persistente: tus cambios nuevos ya no parecen más antiguos que la nube.
- Al sincronizar se suman listas, favoritos, visto, progreso, avisos y perfiles de los dos aparatos.

Misma app que la de Android (0.7), sin cambiar tu `index.html`:

- **Capa de arriba:** `WKWebView` transparente con tu `index.html` (carpeta `web/`).
- **Capa de abajo:** vídeo con **MobileVLCKit** (reproduce `.ts`, `.m3u8`, mkv, mp4…).
- `web/ios-bridge.js` hace de `AndroidAV` (igual que `AvBridge.kt` en Android) y `avplay-shim.js` se queda tal cual.
- Las peticiones a tu servidor Xtream (y Firebase/ntfy) pasan por un proxy local en la app, así que no hay problemas de CORS ni de `http` en página segura (lo que fallaba en la PWA).

## 1. Compilar en la nube (sin Mac)

1. Crea un repositorio **privado** en GitHub y sube el contenido de esta carpeta (incluida `.github/`):
   ```bash
   cd MiIPTV-iOS
   git init -b main
   git add -A
   git commit -m "Mi IPTV iOS"
   git remote add origin https://github.com/TU_USUARIO/MiIPTV-iOS.git
   git push -u origin main
   ```
2. En GitHub: pestaña **Actions → Build IPA**. Se lanza solo con cada push (o pulsa *Run workflow*). Tarda ~10-15 min.
3. Al terminar tienes el `.ipa` sin firmar en dos sitios:
   - **Actions → el build → Artifacts → MiIPTV-ipa** (zip con `MiIPTV.ipa` dentro).
   - **Releases → «Mi IPTV (último build)»** (descarga directa, cómoda desde el propio iPhone).
4. Si falla, abre el build, descarga el artefacto **build-log** y pásamelo: se arregla en un momento.

3b. Con **Codemagic**: usa el workflow `ios-unsigned-ipa` de `codemagic.yaml` y baja el artefacto **`MiTv-v-2.7.ipa`** (o `MiTv-v-2.7.zip` desde Safari, renombrado a `.ipa`). El workflow falla si no existe `Payload/MiIPTV.app/Info.plist`, asi que no puede generar un IPA vacio. Antes de instalar, comprueba que pesa alrededor de 17 MB; un archivo de 166 bytes no sirve.

## 2. Instalar en el iPhone

El `.ipa` sirve igual para los tres métodos; ellos lo firman con tu Apple ID:

- **SideStore** (sin PC para renovar): instala SideStore siguiendo su guía, abre el `.ipa` desde Archivos/SideStore con «+». Se renueva solo cada 7 días con LocalDevVPN activa.
- **AltStore**: con AltServer abierto en el PC y el iPhone en la misma wifi. Se renueva solo.
- **Sideloadly** (PC): arrastra el `.ipa`, pon tu Apple ID y *Start*.
- Primera vez: **Ajustes → Privacidad y seguridad → Modo desarrollador → activar** y reiniciar.

Para el iPhone de tu esposa: repite con **su** Apple ID (cada uno tiene su límite de 3 apps) o usa cuenta de desarrollador + TestFlight.

## 3. Cosas distintas respecto a Android

- Solo horizontal. No hay botón «Salir» real (iOS no deja cerrar la app desde dentro).
- Al pasar a segundo plano o recibir una llamada, la reproducción se pausa (como en Android).
- Los subtítulos los dibuja VLC sobre el vídeo (en Android los pintaba tu HTML).
- «Ajustar / Zoom» se hacen escalando el vídeo; el resultado es el mismo que en Android.
- Los perfiles y ajustes (localStorage) se guardan igual; la copia `iptv_store.json` está en el almacenamiento privado de la app.
- El botón «☁ Sincronizar» sincroniza a mano aunque «Sincronizar sola» esté en **NO**. Ya no hay restaurar copias: al sincronizar se mezclan los datos y los perfiles nuevos se añaden.

## 4. Límites de esta versión

Está **escrita sin poder compilarla ni probarla** (no hay Mac ni Xcode en el entorno donde se generó). La lógica del puente JS sí se probó en simulación. Si el primer build da algún error de compilación o algo no se comporta como en Android, mándame el `build.log` o descríbeme qué pasa y lo ajusto.

Piezas a vigilar en la primera prueba: reproducción de un canal `.ts`, el cambio de canal, pistas de audio/subtítulos, y la copia en la nube (POST a Firebase).

## 5. Errores de red al cargar la lista (Xtream: `get.php` / `player_api.php`)

Desde esta versión el mensaje ya no es genérico: muestra el motivo real, por ejemplo
`Red: NSURLErrorDomain -1202: …certificado…`, `-1004 no se pudo conectar`, `-1001 tiempo agotado`.
Además el proxy acepta certificados no válidos de tu servidor IPTV (no los de Firebase/ntfy) y se identifica
con un User-Agent de navegador.

### Error `-1022` (App Transport Security)
Significa que iOS bloquea una dirección `http://`. El workflow ahora fuerza la excepción de ATS en `Info.plist`
(antes de compilar y otra vez sobre el paquete final) y la imprime en el registro del build
(pasos «Permitir http» y «Empaquetar .ipa»). Si algún día vuelve a salir, abre el build y busca `NSAppTransportSecurity`.


### Ajuste TV (mando) y rendimiento
- Infantil: con el mando, flecha arriba desde los títulos llega a los botones (Menú Infantil / Ordenar / Padres, Sincronizar…) y a la barra de carpetas; flecha abajo vuelve.
- Las sagas se calculan en segundo plano a trozos, para que la app no se quede colgada en catálogos grandes.
