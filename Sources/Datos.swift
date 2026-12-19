import SwiftUI

final class Datos: ObservableObject {
    @Published var equipo: [Ranura: Objeto] { didSet { guardar(equipo, "equipo2") } }
    @Published var builds: [Build] { didSet { guardar(builds, "builds") } }
    @Published var activa: UUID? { didSet { guardar(activa, "activa") } }
    @Published var miParagon: Paragon { didSet { guardar(miParagon, "paragon") } }
    @Published var misDijes: [Nodo] { didSet { guardar(misDijes, "dijes") } }
    /// Dijes y sellos que ya leíste con foto y has quitado del talismán: se quedan aquí para volver a ponerlos sin otra foto.
    @Published var dijesGuardados: [Nodo] { didSet { guardar(dijesGuardados, "dijesGuardados") } }
    @Published var dano: DatosDano { didSet { guardar(dano, "dano") } }
    /// Nombre de mi personaje en toda la app (por defecto «Yo»).
    @Published var nombreYo: String {
        didSet { if perfilBuild == nil { UserDefaults.standard.set(nombreYo, forKey: "nombreYo") } }
    }
    var miNombre: String {
        let n = nombreYo.trimmingCharacters(in: .whitespaces)
        return n.isEmpty ? "Yo" : n
    }
    private var tareaVolcado: DispatchWorkItem?

    /// Si no es nil, este `Datos` es la vista de UNA build: sus pantallas (equipo, Paragon, dijes, daño…)
    /// trabajan con los datos de esa build como si fueran «los míos», y los cambios se vuelcan en `padre`.
    private(set) var perfilBuild: UUID?
    private(set) var padre: Datos?

    /// Vista de una build con las mismas pantallas que mi personaje.
    init(build id: UUID, padre: Datos) {
        let b = padre.builds.first { $0.id == id }
        perfilBuild = id
        self.padre = padre
        equipo = b?.equipo ?? [:]
        builds = padre.builds
        activa = nil
        miParagon = b?.paragon ?? Paragon()
        misDijes = Self.asignarHuecos(b?.dijes ?? [])
        dijesGuardados = b?.dijesGuardados ?? []
        dano = b?.dano ?? DatosDano()
        nombreYo = padre.nombreYo
    }

    init() {
        equipo = Self.cargar("equipo2") ?? [:]
        builds = Self.cargar("builds") ?? [Build(nombre: "Mi Torbellino")]
        activa = Self.cargar("activa")
        miParagon = Self.cargar("paragon") ?? Paragon()
        misDijes = Self.asignarHuecos(Self.cargar("dijes") ?? [])
        dijesGuardados = Self.cargar("dijesGuardados") ?? []
        dano = Self.cargar("dano") ?? DatosDano()
        nombreYo = UserDefaults.standard.string(forKey: "nombreYo") ?? "Yo"
        // Instalación nueva con una copia automática en Documentos: se recupera sola.
        let vacio = UserDefaults.standard.data(forKey: "builds") == nil && UserDefaults.standard.data(forKey: "equipo2") == nil
        if vacio, let c = Copias.leer(Copias.principal), !c.builds.isEmpty || !c.equipo.isEmpty {
            _ = restaurar(c, reemplazar: true)
        }
    }

    var buildActiva: Build? { builds.first { $0.id == activa } ?? builds.first }

    func meta(_ r: Ranura, en b: Build?) -> Meta {
        if let m = b?.metas[r] { return m }
        // Una build sin nada en esa ranura no pide nada: no se le inventan afijos genéricos.
        return Meta()
    }

    /// Punto de partida genérico para Torbellino. No está sacado de ninguna build.
    static func genericas(_ r: Ranura) -> [Stat] {
        switch r {
        case .yelmo: return [.reutilizacion, .fuerza, .vida, .costeRecursos, .genRecursos]
        case .peto, .pantalones: return [.vida, .fuerza, .armadura, .costeRecursos, .regenFuria]
        case .guantes: return [.torbellino, .multCritico, .probCritico, .fuerza, .danoCritico]
        case .botas: return [.velMovimiento, .fuerza, .vida, .regenFuria]
        case .amuleto: return [.reutilizacion, .velAtaque, .velMovimiento, .fuerza, .danoCritico]
        case .anillo1, .anillo2: return [.probCritico, .danoCritico, .multVulnerable, .fuerza, .reutilizacion, .vida]
        default: return [.multCritico, .multTodo, .danoArma, .fuerza, .vida, .probCritico]
        }
    }

    /// Convierte un objeto leído en lo que la build pide para esa ranura.
    static func meta(de o: Objeto) -> Meta {
        // El golpe maestro primero: es lo que más se ha querido potenciar.
        let orden = Stat.allCases.filter { o.stats[$0] != nil }
        let prioridades = o.maestro + orden.filter { !o.maestro.contains($0) }
        let texto = (o.esUnico ? o.poderUnico : o.aspecto).trimmingCharacters(in: .whitespacesAndNewlines)
        return Meta(prioridades: prioridades, poder: o.esUnico ? o.nombre : o.aspecto, engarces: o.engarces,
                    valores: o.stats.isEmpty ? nil : o.stats, nombre: o.nombre,
                    poderTexto: texto.isEmpty ? nil : texto, tipo: o.tipo)
    }

    /// Build nueva y vacía de verdad: sin piezas, sin afijos, sin Paragon, sin dijes y sin hoja de daño.
    @discardableResult
    func crearBuildVacia() -> UUID {
        let b = Build(nombre: "Build \(builds.count + 1)", metas: [:], avisos: nil, paragon: nil,
                      dijes: nil, dijesGuardados: nil, equipo: nil, dano: nil)
        builds.append(b)
        return b.id
    }

    func crearDesdeEquipo() {
        var b = Build(nombre: "Build \(builds.count + 1)")
        for (r, o) in equipo { b.metas[r] = Self.meta(de: o) }
        builds.append(b)
    }

    func usar(_ o: Objeto, en ranura: Ranura, build id: UUID) {
        guard let i = builds.firstIndex(where: { $0.id == id }) else { return }
        builds[i].metas[ranura] = Self.meta(de: o)
    }

    /// Mezcla varias builds. El orden de `fuentes` desempata: manda la primera.
    /// No simula daño: elige lo que más se repite y lo que antes aparece en las listas.
    func mezclar(_ fuentes: [Build]) {
        var mixta = Build(nombre: "Mixta \(builds.count + 1)")
        var avisos: [String] = []
        var usados: Set<String> = []  // un mismo aspecto no se acumula en dos ranuras

        for r in Ranura.allCases {
            let metas = fuentes.map { meta(r, en: $0) }

            var puntos: [Stat: Int] = [:]
            for m in metas {
                for (i, s) in m.prioridades.enumerated() { puntos[s, default: 0] += max(10 - i, 1) }
            }
            let orden = Stat.allCases.filter { puntos[$0] != nil }.sorted { puntos[$0]! > puntos[$1]! }

            var votos: [String: Int] = [:]
            for m in metas where !m.poder.isEmpty { votos[Comparador.clave(m.poder), default: 0] += 1 }
            let candidatos = metas.enumerated()
                .filter { !$0.element.poder.isEmpty }
                .sorted {
                    let a = votos[Comparador.clave($0.element.poder)]!, b = votos[Comparador.clave($1.element.poder)]!
                    return a != b ? a > b : $0.offset < $1.offset
                }
                .map(\.element)
            let elegido = candidatos.first { !usados.contains(Comparador.clave($0.poder)) }
            if let e = elegido { usados.insert(Comparador.clave(e.poder)) }
            if votos.count > 1 {
                let otros = Set(candidatos.map(\.poder)).subtracting([elegido?.poder ?? ""])
                avisos.append("\(r.rawValue): elegido «\(elegido?.poder ?? "ninguno")». Descartado: \(otros.sorted().joined(separator: " / "))")
            }

            let engarces = elegido?.engarces ?? metas.first { !$0.engarces.isEmpty }?.engarces ?? []
            mixta.metas[r] = Meta(prioridades: Array(orden.prefix(5)), poder: elegido?.poder ?? "", engarces: engarces)
        }
        mixta.avisos = avisos
        builds.append(mixta)
        activa = mixta.id
    }

    /// Importa el texto de una página de D4Builds (equipo y/o paragon) y lo guarda en la build del mismo nombre.
    func importar(_ texto: String) -> String {
        let equipo = Importador.crear(texto)
        let paragon = Importador.paragon(texto)
        guard equipo != nil || paragon != nil else {
            return "No veo ni equipo ni paragon. Espera a que cargue del todo y repite."
        }
        let nombre = equipo?.nombre ?? Importador.titulo(texto) ?? "Build de D4Builds"
        let i = builds.firstIndex { $0.nombre == nombre }
        var b = i.map { builds[$0] } ?? Build(nombre: nombre)
        var partes: [String] = []
        if let e = equipo { b.metas = e.metas; b.avisos = e.avisos; partes.append("equipo") }
        if let p = paragon { b.paragon = p; partes.append("paragon (\(p.tableros.count) tableros)") }
        if let i { builds[i] = b } else { builds.append(b) }
        activa = b.id
        _ = traducirTodo()
        return "\(i == nil ? "Creada" : "Actualizada"): \(nombre), con \(partes.joined(separator: " y ")). Está en Builds."
    }

    /// Importa una build desde el HTML de op.gg.
    func importarOPGG(_ html: String) -> String {
        guard let e = ImportadorOPGG.crear(html) else {
            return "No encuentro el equipo en esa página de op.gg. Espera a que cargue del todo y repite."
        }
        let i = builds.firstIndex { $0.nombre == e.nombre }
        var b = i.map { builds[$0] } ?? Build(nombre: e.nombre)
        b.metas = e.metas
        b.avisos = e.avisos
        if let i { builds[i] = b } else { builds.append(b) }
        activa = b.id
        return "\(i == nil ? "Creada" : "Actualizada"): \(e.nombre), con \(e.metas.count) piezas. Está en Builds."
    }

    /// Dibujo del juego para una ranura vacía: el de una pieza de esa ranura de alguna build importada.
    func iconoRanura(_ r: Ranura) -> String? {
        for b in builds { if let u = b.metas[r]?.iconoURL { return u } }
        return nil
    }

    func anadirNodoBuild(_ n: Nodo, buildID: UUID, indice: Int) {
        guard let i = builds.firstIndex(where: { $0.id == buildID }),
              let p = builds[i].paragon, p.tableros.indices.contains(indice) else { return }
        builds[i].paragon?.tableros[indice].nodos.append(n)
    }

    func quitarNodosBuild(buildID: UUID, indice: Int, en posiciones: IndexSet) {
        guard let i = builds.firstIndex(where: { $0.id == buildID }),
              let p = builds[i].paragon, p.tableros.indices.contains(indice) else { return }
        builds[i].paragon?.tableros[indice].nodos.remove(atOffsets: posiciones)
    }

    func anadirDijeBuild(_ n: Nodo, buildID: UUID) {
        guard let i = builds.firstIndex(where: { $0.id == buildID }) else { return }
        builds[i].dijes = (builds[i].dijes ?? []) + [n]
    }

    func quitarDijesBuild(buildID: UUID, en posiciones: IndexSet) {
        guard let i = builds.firstIndex(where: { $0.id == buildID }) else { return }
        var l = builds[i].dijes ?? []
        l.remove(atOffsets: posiciones)
        builds[i].dijes = l
    }

    func guardarGlifoBuild(_ n: Nodo, buildID: UUID, indice: Int) {
        guard let i = builds.firstIndex(where: { $0.id == buildID }),
              let p = builds[i].paragon, p.tableros.indices.contains(indice) else { return }
        builds[i].paragon?.tableros[indice].aplicarGlifo(n)
    }

    func guardarGlifoMio(_ n: Nodo, indice: Int) {
        asegurarTableros(indice + 1)
        miParagon.tableros[indice].aplicarGlifo(n)
    }

    func anadirNodoMio(_ n: Nodo, indice: Int) {
        asegurarTableros(indice + 1)
        miParagon.tableros[indice].nodos.append(n)
    }

    func quitarNodosMios(indice: Int, en posiciones: IndexSet) {
        guard miParagon.tableros.indices.contains(indice) else { return }
        miParagon.tableros[indice].nodos.remove(atOffsets: posiciones)
    }

    func asegurarTableros(_ n: Int) {
        while miParagon.tableros.count < n { miParagon.tableros.append(Tablero()) }
    }

    /// Las builds también tienen 5 tableros fijos.
    func asegurarTablerosBuild(_ id: UUID, _ n: Int) {
        guard let i = builds.firstIndex(where: { $0.id == id }) else { return }
        if builds[i].paragon == nil { builds[i].paragon = Paragon() }
        while (builds[i].paragon?.tableros.count ?? 0) < n { builds[i].paragon?.tableros.append(Tablero()) }
    }

    /// Pasa a un tablero lo leído de una foto o de una web, sin tocar su posición ni sus nodos marcados.
    func aplicarLectura(_ t: Tablero, en indice: Int) {
        asegurarTableros(indice + 1)
        var m = miParagon.tableros[indice]
        if !t.nombre.isEmpty { m.nombre = t.nombre }
        if !t.glifo.isEmpty && m.glifoNombreFoto == nil { m.glifo = t.glifo }
        if let g = t.glifoNombreFoto { m.glifoNombreFoto = g }
        if t.puntos != nil { m.puntos = t.puntos }
        for a in Tablero.atributos where t[keyPath: a.ruta] != nil { m[keyPath: a.ruta] = t[keyPath: a.ruta] }
        miParagon.tableros[indice] = m
    }

    func copiarNombres(de p: Paragon) {
        asegurarTableros(p.tableros.count)
        for (i, t) in p.tableros.enumerated() where miParagon.tableros[i].nombre.isEmpty {
            miParagon.tableros[i].nombre = t.nombre
        }
    }

    // MARK: Editar lo ya guardado

    func cambiarNodoBuild(_ n: Nodo, buildID: UUID, indice: Int) {
        guard let i = builds.firstIndex(where: { $0.id == buildID }),
              let p = builds[i].paragon, p.tableros.indices.contains(indice),
              let j = p.tableros[indice].nodos.firstIndex(where: { $0.id == n.id }) else { return }
        builds[i].paragon?.tableros[indice].nodos[j] = n
    }

    func cambiarNodoMio(_ n: Nodo, indice: Int) {
        guard miParagon.tableros.indices.contains(indice),
              let j = miParagon.tableros[indice].nodos.firstIndex(where: { $0.id == n.id }) else { return }
        miParagon.tableros[indice].nodos[j] = n
    }

    func cambiarDijeBuild(_ n: Nodo, buildID: UUID) {
        guard let i = builds.firstIndex(where: { $0.id == buildID }),
              let j = builds[i].dijes?.firstIndex(where: { $0.id == n.id }) else { return }
        builds[i].dijes?[j] = n
    }

    // MARK: Huecos del talismán (cada dije tiene su hueco fijo)

    /// Da un hueco (0…5) a cada dije que no lo tenga o lo tenga repetido, respetando los que ya lo tienen.
    static func asignarHuecos(_ l: [Nodo]) -> [Nodo] {
        var r = l
        var usados = Set<Int>()
        for i in r.indices where !r[i].esSello {
            if let h = r[i].hueco, (0..<6).contains(h), !usados.contains(h) { usados.insert(h) } else { r[i].hueco = nil }
        }
        for i in r.indices where !r[i].esSello && r[i].hueco == nil {
            if let h = (0..<6).first(where: { !usados.contains($0) }) { r[i].hueco = h; usados.insert(h) }
        }
        return r
    }

    /// Repara los huecos (copias antiguas, restauraciones…). No hace nada si ya están bien.
    func ordenarHuecos() {
        let n = Self.asignarHuecos(misDijes)
        if n.map(\.hueco) != misDijes.map(\.hueco) { misDijes = n }
    }

    /// Huecos de dije que da el sello puesto. Sin sello no hay ninguno: todos quedan con candado.
    var huecosDelSello: Int {
        guard let s = misDijes.first(where: { $0.esSello }) else { return 0 }
        return s.huecosTotales
    }

    /// Cierra los huecos que el sello actual no da: el dije que llevaban pasa a guardados.
    /// Si el sello nuevo da más huecos no hace falta nada: se destapan solos.
    func ajustarHuecos() {
        let n = huecosDelSello
        let sobran = misDijes.filter { !$0.esSello && ($0.hueco ?? 0) >= n }
        guard !sobran.isEmpty else { return }
        for d in sobran { guardarEnReserva(d) }
        misDijes.removeAll { !$0.esSello && ($0.hueco ?? 0) >= n }
    }

    /// Pone un dije en el hueco `k` si está libre y abierto; si no, en el primer hueco libre de los que da el sello.
    @discardableResult
    func colocarDije(_ n: Nodo, en k: Int?) -> Bool {
        let abiertos = min(huecosDelSello, 6)
        let ocupados = Set(misDijes.filter { !$0.esSello }.compactMap(\.hueco))
        var destino: Int?
        if let k, (0..<abiertos).contains(k), !ocupados.contains(k) { destino = k }
        else { destino = (0..<abiertos).first { !ocupados.contains($0) } }
        guard let h = destino else { return false }
        var d = n
        d.sello = nil
        d.hueco = h
        misDijes.append(d)
        sacarDeReserva(d)
        return true
    }

    /// Cambia el dije de un hueco por otro, sin tocar los demás huecos. El que estaba se queda guardado.
    func reemplazarDije(_ n: Nodo, enHueco k: Int) {
        if let viejo = misDijes.first(where: { !$0.esSello && $0.hueco == k }) { guardarEnReserva(viejo) }
        misDijes.removeAll { !$0.esSello && $0.hueco == k }
        var d = n
        d.sello = nil
        d.hueco = k
        misDijes.append(d)
        sacarDeReserva(d)
    }

    // MARK: Dijes y sellos guardados (quitados del talismán pero sin perder la foto)

    private func guardarEnReserva(_ n: Nodo) {
        var d = n
        d.hueco = nil
        let c = Comparador.clave(d.nombre)
        dijesGuardados.removeAll { Comparador.clave($0.nombre) == c }
        dijesGuardados.append(d)
    }

    private func sacarDeReserva(_ n: Nodo) {
        let c = Comparador.clave(n.nombre)
        if dijesGuardados.contains(where: { Comparador.clave($0.nombre) == c }) {
            dijesGuardados.removeAll { Comparador.clave($0.nombre) == c }
        }
    }

    /// Quita un dije o el sello del talismán, pero lo deja guardado.
    /// Si es el sello, los huecos que daba se cierran y sus dijes también pasan a guardados.
    func quitarMio(_ n: Nodo) {
        guard let j = misDijes.firstIndex(where: { $0.id == n.id }) else { return }
        let d = misDijes.remove(at: j)
        guardarEnReserva(d)
        if d.esSello { ajustarHuecos() }
    }

    /// Borra de verdad un dije guardado.
    func descartarGuardado(_ n: Nodo) {
        dijesGuardados.removeAll { $0.id == n.id }
    }

    /// Guardados que no están puestos ahora: sellos o dijes.
    func guardadosLibres(sello: Bool) -> [Nodo] {
        let puestos = Set(misDijes.map { Comparador.clave($0.nombre) })
        return dijesGuardados.filter { $0.esSello == sello && !puestos.contains(Comparador.clave($0.nombre)) }
    }

    /// Pone un dije guardado en el hueco `k` (si había otro, ese pasa a guardados). Falso si el hueco no está abierto.
    @discardableResult
    func ponerGuardado(_ n: Nodo, enHueco k: Int) -> Bool {
        guard (0..<min(huecosDelSello, 6)).contains(k) else { return false }
        if misDijes.contains(where: { !$0.esSello && $0.hueco == k }) {
            reemplazarDije(n, enHueco: k)
            return true
        }
        return colocarDije(n, en: k)
    }

    /// Cambia el sello. El anterior se queda guardado. Si el nuevo da menos huecos, los que sobran
    /// se cierran y sus dijes pasan a guardados; si da más, se destapan.
    func ponerSello(_ n: Nodo) {
        if let viejo = misDijes.first(where: { $0.esSello }) { guardarEnReserva(viejo) }
        misDijes.removeAll { $0.esSello }
        var s = n
        s.sello = true
        s.hueco = nil
        misDijes.insert(s, at: 0)
        sacarDeReserva(s)
        ajustarHuecos()
    }

    func cambiarDijeMio(_ n: Nodo) {
        guard let j = misDijes.firstIndex(where: { $0.id == n.id }) else { return }
        misDijes[j] = n
        if n.esSello { ajustarHuecos() }   // corregir el texto del sello puede cambiar sus huecos
    }

    // MARK: Vista de una build (ver `init(build:padre:)`)

    /// Vuelca en la build lo que se ha cambiado en su vista. `clave` dice qué parte cambió.
    func actualizarBuild(_ id: UUID, desde p: Datos, clave: String) {
        guard let i = builds.firstIndex(where: { $0.id == id }) else { return }
        switch clave {
        case "equipo2":
            // Las piezas cambiadas pasan también a lo que la build «pide» (para comparar), sin perder su dibujo.
            let antes = builds[i].equipo ?? [:]
            for r in Ranura.allCases {
                guard let nueva = p.equipo[r], !(antes[r]?.mismaPieza(nueva) ?? false) else { continue }
                var m = Self.meta(de: nueva)
                if let viejo = builds[i].metas[r] {
                    m.iconoURL = viejo.iconoURL
                    m.poderIngles = viejo.poderIngles
                }
                builds[i].metas[r] = m
            }
            builds[i].equipo = p.equipo.isEmpty ? nil : p.equipo
        case "paragon":
            builds[i].paragon = p.miParagon
        case "dijes":
            builds[i].dijes = p.misDijes
        case "dijesGuardados":
            builds[i].dijesGuardados = p.dijesGuardados.isEmpty ? nil : p.dijesGuardados
        case "dano":
            builds[i].dano = p.dano
        default:
            break
        }
    }

    /// Pasa por la tabla de traducciones los nombres de tableros, glifos, nodos y dijes. Devuelve cuántos cambió.
    func traducirTodo() -> Int {
        var cambios = 0
        func tr(_ s: String) -> String {
            let n = Traductor.es(s)
            if n != s { cambios += 1 }
            return n
        }
        func lista(_ l: [Nodo]) -> [Nodo] {
            l.map { var n = $0; n.nombre = tr(n.nombre); return n }
        }
        func tab(_ x: Tablero) -> Tablero {
            var y = x
            y.nombre = tr(y.nombre)
            y.glifo = tr(y.glifo)
            y.glifoNombreFoto = y.glifoNombreFoto.map { tr($0) }
            y.nodos = lista(y.nodos)
            return y
        }
        for i in builds.indices {
            if var p = builds[i].paragon {
                p.tableros = p.tableros.map { tab($0) }
                builds[i].paragon = p
            }
            if let d = builds[i].dijes { builds[i].dijes = lista(d) }
        }
        miParagon.tableros = miParagon.tableros.map { tab($0) }
        misDijes = lista(misDijes)
        dijesGuardados = lista(dijesGuardados)
        return cambios
    }

    private func guardar<T: Encodable>(_ v: T, _ clave: String) {
        if let id = perfilBuild {
            // Vista de una build: nada va a UserDefaults, se vuelca en la build del padre.
            if clave != "builds" && clave != "activa" { padre?.actualizarBuild(id, desde: self, clave: clave) }
            return
        }
        UserDefaults.standard.set(try? JSONEncoder().encode(v), forKey: clave)
        programarVolcado()
    }

    /// Escribe el archivo de copia 2 segundos después del último cambio.
    private func programarVolcado() {
        tareaVolcado?.cancel()
        let t = DispatchWorkItem { [weak self] in self?.volcarArchivo() }
        tareaVolcado = t
        DispatchQueue.main.asyncAfter(deadline: .now() + 2, execute: t)
    }
    private static func cargar<T: Decodable>(_ clave: String) -> T? {
        UserDefaults.standard.data(forKey: clave).flatMap { try? JSONDecoder().decode(T.self, from: $0) }
    }
}
