import SwiftUI
import PhotosUI
import WebKit
import UniformTypeIdentifiers

@main
struct D4App: App {
    @StateObject private var datos = Datos()

    init() {
        // Más memoria y disco para guardar los dibujos que se cargan de la web.
        URLCache.shared = URLCache(memoryCapacity: 30_000_000, diskCapacity: 400_000_000)
        BarraTeclado.activar()
    }

    var body: some Scene {
        WindowGroup {
            TabView {
                PerfilesVista().tabItem { Label("Perfiles", systemImage: "person.2") }
                ComparaVista().tabItem { Label("Comparar", systemImage: "rectangle.split.3x1") }
                CompararVista().tabItem { Label("Objeto", systemImage: "camera") }
            }
            .environmentObject(datos)
            .tint(.orange)
            .preferredColorScheme(.dark)
        }
    }
}

func formato(_ v: Double) -> String { v.formatted(.number.locale(Locale(identifier: "es_ES"))) }

struct CompararVista: View {
    @EnvironmentObject var datos: Datos
    @State private var cola: [UIImage] = []  // imágenes elegidas que faltan por leer
    @State private var objeto: Objeto?
    @State private var ranura: Ranura = .yelmo
    @State private var estado = ""

    var body: some View {
        NavigationStack {
            List {
                Section {
                    BotonesImagen { imgs in
                        var resto = imgs
                        let primera = resto.removeFirst()
                        cola = resto
                        Task { await procesar(primera) }
                    }
                    if !cola.isEmpty {
                        Button("Siguiente imagen (quedan \(cola.count))", systemImage: "forward") {
                            let img = cola.removeFirst()
                            Task { await procesar(img) }
                        }
                    }
                    if !estado.isEmpty { Text(estado).foregroundStyle(.secondary) }
                }
                Section {
                    FotosDeUnObjeto { o in
                        objeto = o
                        if let r = Lector.ranura(de: o) { ranura = r }
                        estado = Lector.ranura(de: o) == nil ? "Elige la ranura abajo." : ""
                    }
                } header: {
                    Text("Varias fotos de un mismo objeto")
                } footer: {
                    Text("Para cuando la información no cabe en una foto. No se guarda nada.")
                }
                Section {
                    NavigationLink { ComprobarDos() } label: {
                        EnlaceGrande(simbolo: "arrow.left.arrow.right", titulo: "Comprobar dos objetos",
                                     detalle: "Dos fotos, lado a lado. No guarda nada")
                    }
                    .listRowBackground(Color.clear)
                }
                if let o = objeto { resultado(o) }
            }
            .navigationTitle("Objeto")
        }
    }

    @ViewBuilder private func resultado(_ o: Objeto) -> some View {
        Section("Leído (comprueba los números)") {
            HStack(spacing: 12) {
                Baldosa(icono: ranura.icono, rareza: o.rareza, tam: 54)
                VStack(alignment: .leading, spacing: 2) {
                    Text(o.nombre).bold()
                    Text("\(o.tipo) · \(o.poder)").font(.footnote).foregroundStyle(.secondary)
                }
            }
            FichaObjeto(objeto: o)
            Picker("Ranura", selection: $ranura) {
                ForEach(Ranura.allCases) { Text($0.rawValue).tag($0) }
            }
        }
        Section("Frente a lo que llevas puesto") {
            if let puesto = datos.equipo[ranura] {
                TablaObjetos(a: puesto, b: o, nombreA: "Puesto", nombreB: "Nuevo", icono: ranura.icono)
                    .listRowBackground(Color.clear)
            } else {
                Text("No tienes nada guardado en \(ranura.rawValue). Para comparar sin guardar, usa «Comprobar dos objetos».")
                    .font(.footnote)
            }
        }
        if datos.equipo[ranura] != nil {
            ForEach(datos.builds) { b in
                if let v = Comparador.comparar(nuevo: o, ranura: ranura, equipo: datos.equipo,
                                               meta: datos.meta(ranura, en: b)) {
                    Section("Según \(b.nombre)") {
                        Text(v.titulo).font(.title2.bold())
                            .foregroundStyle(v.titulo == "CÁMBIALO" ? .green : (v.titulo == "DUDOSO" ? .orange : .red))
                        DisclosureGroup("Ganas (\(v.ganas.count))") {
                            ForEach(v.ganas, id: \.self) { Text($0).foregroundStyle(.green) }
                        }
                        DisclosureGroup("Pierdes (\(v.pierdes.count))") {
                            ForEach(v.pierdes, id: \.self) { Text($0).foregroundStyle(.red) }
                        }
                        ForEach(v.notas, id: \.self) { Text($0).font(.footnote) }
                    }
                }
            }
        }
        if let c = Dano.cambio(datos.danoEfectivo, viejo: datos.equipo[ranura], nuevo: o) {
            Section("Daño estimado al ponértelo") {
                LabeledContent("Golpe", value: Dano.porcentaje(c.golpe))
                    .foregroundStyle(c.golpe >= 0 ? Color.green : Color.red)
                LabeledContent("DPS", value: Dano.porcentaje(c.dps))
                    .foregroundStyle(c.dps >= 0 ? Color.green : Color.red)
                ForEach(c.notas, id: \.self) { Text($0).font(.footnote) }
            }
        }
        Section {
            Button("Guardar como equipado en \(ranura.rawValue)") {
                datos.equipo[ranura] = o
                estado = "Guardado en \(ranura.rawValue)."
                objeto = nil
            }
            Menu("Usar como objetivo de una build") {
                ForEach(datos.builds) { b in
                    Button(b.nombre) {
                        datos.usar(o, en: ranura, build: b.id)
                        estado = "Añadido a \(b.nombre)."
                    }
                }
            }
        }
        Section {
            DisclosureGroup("Texto leído") { Text(o.texto).font(.footnote).textSelection(.enabled) }
        }
    }

    @MainActor private func procesar(_ img: UIImage) async {
        estado = "Leyendo…"
        objeto = nil
        do {
            guard let o = Lector.interpretar(try await Lector.leer(img)) else {
                estado = "No encuentro «poder de objeto». Repite la foto con el recuadro entero."
                return
            }
            objeto = o
            if let r = Lector.ranura(de: o) { ranura = r }
            estado = Lector.ranura(de: o) == nil ? "Elige la ranura abajo." : ""
        } catch {
            estado = "Error al leer: \(error.localizedDescription)"
        }
    }
}

struct FichaObjeto: View {
    let objeto: Objeto
    var body: some View {
        ForEach(objeto.afijos) { l in
            FilaAfijoColor(linea: l)
        }
        if let b = objeto.base, !b.isEmpty {
            Text("Base: " + b.joined(separator: " · ") + " · \(objeto.poder) de poder").font(.footnote).foregroundStyle(.secondary)
        }
        if !objeto.aspecto.isEmpty { Text("Imprimido: \(objeto.aspecto)").font(.footnote) }
        if !objeto.poderUnico.isEmpty { Text("Poder: \(objeto.poderUnico)").font(.footnote) }
        ForEach(objeto.conjuntos, id: \.self) { Text("Conjunto: \($0) \(objeto.bonusConjunto)").font(.footnote) }
        ForEach(Array(objeto.engarces.enumerated()), id: \.offset) { Text("Engarce: \($0.element)").font(.footnote) }
    }
}

/// Añade una pieza a una ranura concreta, con foto o a mano.
struct AnadirEquipo: View {
    @EnvironmentObject var datos: Datos
    @Environment(\.dismiss) private var cerrar
    let ranura: Ranura
    @State private var objeto: Objeto?
    @State private var estado = ""

    var body: some View {
        List {
            Section {
                FotosDeUnObjeto { o in objeto = o; estado = "" }
                if !estado.isEmpty { Text(estado).font(.footnote).foregroundStyle(.secondary) }
            } header: {
                Text("Fotos del objeto")
            } footer: {
                Text("Si no cabe todo en una foto, haz varias: se leen juntas y no se guarda nada hasta que pulses Guardar.")
            }
            if let o = objeto {
                Section("Leído (comprueba los números)") {
                    Text(o.nombre).bold()
                    FichaObjeto(objeto: o)
                }
                Section {
                    Button("Guardar en \(ranura.rawValue)") {
                        datos.equipo[ranura] = o
                        cerrar()
                    }
                }
            }
            Section {
                Button("Crear a mano") {
                    datos.equipo[ranura] = Objeto(nombre: ranura.rawValue, tipo: "", poder: 0, stats: [:], texto: "")
                    cerrar()
                }
            } footer: {
                Text("Se crea vacío y lo rellenas con «Editar».")
            }
        }
        .navigationTitle(ranura.rawValue)
    }

    @MainActor private func leer(_ img: UIImage) async {
        estado = "Leyendo…"
        objeto = nil
        do {
            guard let o = Lector.interpretar(try await Lector.leer(img)) else {
                estado = "No encuentro «poder de objeto». Repite la foto con el recuadro entero."
                return
            }
            objeto = o
            estado = ""
        } catch {
            estado = "Error al leer: \(error.localizedDescription)"
        }
    }
}

struct EquipoVista: View {
    @EnvironmentObject var datos: Datos

    private var esBuild: Bool { datos.perfilBuild != nil }

    var body: some View {
        List {
            if esBuild {
                // Leer varias piezas de la build a la vez con fotos (una foto por pieza).
                EquipoDesdeFotos { piezas in
                    for p in piezas { datos.equipo[p.ranura] = p.objeto }
                }
            }
            Section {
                ForEach(Ranura.allCases) { r in fila(r) }
            }
        }
        .navigationTitle(esBuild ? "Equipo de la build" : "Mi equipo")
        .toolbar { ToolbarItem(placement: .topBarTrailing) { NavigationLink("Bonus") { ResumenEquipo() } } }
    }

    /// Lo que la build «pide» en esa ranura, frente a mi pieza (la pantalla de siempre de las builds).
    @ViewBuilder private func pideLaBuild(_ r: Ranura) -> some View {
        if let padre = datos.padre, let id = datos.perfilBuild {
            NavigationLink {
                MetaVista(id: id, ranura: r).environmentObject(padre)
            } label: {
                Label("Lo que pide la build frente a mi pieza", systemImage: "list.bullet.rectangle")
            }
        }
    }

    @ViewBuilder private func fila(_ r: Ranura) -> some View {
        if let o = datos.equipo[r] {
            DisclosureGroup {
                FichaObjeto(objeto: o)
                NavigationLink("Editar") { EditarObjeto(ranura: r) }
                pideLaBuild(r)
                Button("Quitar", role: .destructive) { datos.equipo[r] = nil }
            } label: {
                HStack(spacing: 12) {
                    Baldosa(icono: r.icono, rareza: o.rareza, url: datos.iconoConocido(o) ?? (esBuild ? nil : datos.iconoRanura(r)), silueta: r.silueta)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(o.nombre).font(.subheadline.bold()).lineLimit(2)
                        Text(r.rawValue).font(.caption).foregroundStyle(.secondary)
                    }
                }
            }
        } else if esBuild {
            // Una build importada de una web solo trae lo que pide (afijos y poder), no la pieza completa.
            let miBuild = datos.padre?.builds.first(where: { $0.id == datos.perfilBuild })
            let m: Meta? = miBuild?.metas[r]
            let titulo: String = {
                if let n = m?.nombre, !n.isEmpty { return n }
                if let p = m?.poder, !p.isEmpty { return p }
                return r.rawValue
            }()
            DisclosureGroup {
                NavigationLink { AnadirEquipo(ranura: r) } label: {
                    Label("Añadir la pieza con foto", systemImage: "camera")
                }
                pideLaBuild(r)
            } label: {
                HStack(spacing: 12) {
                    Baldosa(icono: r.icono,
                            rareza: m.map { Datos.rareza(tipo: $0.tipo ?? "", poder: $0.poder) },
                            url: m?.iconoURL, silueta: r.silueta)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(titulo).font(.subheadline.bold()).lineLimit(2)
                        Text(m == nil ? "\(r.rawValue) · vacío" : "\(r.rawValue) · solo lo que pide la build")
                            .font(.caption).foregroundStyle(.secondary)
                    }
                }
            }
        } else {
            NavigationLink { AnadirEquipo(ranura: r) } label: {
                HStack(spacing: 12) {
                    Baldosa(icono: r.icono, rareza: nil, silueta: r.silueta)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(r.rawValue).font(.subheadline.bold())
                        Text("Vacío · toca para añadirlo con una foto").font(.caption).foregroundStyle(.secondary)
                    }
                }
            }
        }
    }
}

/// Las filas de «Mi personaje» y «Daño». Son las mismas para mi personaje y para cada build
/// (la build llega con su propio `Datos`, así que todas las pantallas trabajan con sus datos).
struct FilasPerfil: View {
    @EnvironmentObject var datos: Datos
    var body: some View {
        Section(datos.perfilBuild == nil ? "Mi personaje" : "Personaje de la build") {
            NavigationLink { EquipoVista() } label: { Label("Equipo", systemImage: "shield") }
            NavigationLink { ParagonVista() } label: { Label("Paragon", systemImage: "square.grid.3x3") }
            NavigationLink { DijesVista() } label: { Label("Sellos y dijes", systemImage: "seal") }
            NavigationLink { PericiaVista() } label: { Label("Pericia con armas", systemImage: "scope") }
        }
        Section("Daño") {
            NavigationLink { DanoVista() } label: { Label("Hoja de personaje y daño", systemImage: "flame") }
            NavigationLink { AporteVista() } label: { Label("Qué aporta cada pieza", systemImage: "chart.bar") }
        }
    }
}

/// Mi personaje: todo lo mío en un sitio.
struct PerfilYo: View {
    @EnvironmentObject var datos: Datos
    var body: some View {
        List {
            Section {
                TextField("Yo", text: $datos.nombreYo)
            } header: {
                Text("Nombre de mi personaje")
            } footer: {
                Text("Es el nombre que sale en Comparar y en Perfiles. Vacío = «Yo».")
            }
            FilasPerfil()
        }
        .navigationTitle(datos.miNombre)
    }
}

struct PerfilesVista: View {
    @EnvironmentObject var datos: Datos
    @State private var irA: UUID?
    @State private var nuevaConFotos = false
    var body: some View {
        NavigationStack {
            List {
                Section(datos.miNombre) {
                    NavigationLink { PerfilYo() } label: { Label("Mi personaje", systemImage: "person.fill") }
                }
                Section("Builds") {
                    ForEach(datos.builds) { b in
                        NavigationLink { BuildDetalle(id: b.id) } label: { Label(b.nombre, systemImage: "list.bullet.rectangle") }
                    }
                    .onDelete { datos.builds.remove(atOffsets: $0) }
                }
                Section {
                    Button("Crear desde mi equipo") { datos.crearDesdeEquipo() }
                    Button("Crear build con fotos", systemImage: "camera") { nuevaConFotos = true }
                    Button("Crear build vacía") { datos.crearBuildVacia() }
                    if datos.builds.count >= 2 {
                        NavigationLink("Comparar dos builds") { CompararBuilds() }
                        NavigationLink("Crear build mixta") { MezclarBuilds() }
                    }
                    NavigationLink("Crear desde un enlace") { BuildVista() }
                    NavigationLink("Traducciones de nombres") { TraduccionesVista() }
                    NavigationLink("Mis datos y copias de seguridad") { DatosVista() }
                }
            }
            .navigationTitle("Perfiles")
            .navigationDestination(item: $irA) { BuildDetalle(id: $0) }
            .navigationDestination(isPresented: $nuevaConFotos) {
                NuevaBuildConFotos { id in
                    nuevaConFotos = false
                    DispatchQueue.main.async { irA = id }
                }
            }
        }
    }
}

/// Crear una build con fotos: primero se hacen las fotos o se eligen los archivos de las piezas,
/// y solo al guardar se crea la build (vacía de todo lo demás) y se abre su menú.
struct NuevaBuildConFotos: View {
    @EnvironmentObject var datos: Datos
    let alCrear: (UUID) -> Void

    private func crear(_ piezas: [PiezaLeida]) {
        var b = Build(nombre: "Build \(datos.builds.count + 1)")
        var eq: [Ranura: Objeto] = [:]
        for p in piezas {
            eq[p.ranura] = p.objeto
            b.metas[p.ranura] = Datos.meta(de: p.objeto)
        }
        b.equipo = eq.isEmpty ? nil : eq
        datos.builds.append(b)
        alCrear(b.id)
    }

    var body: some View {
        List {
            EquipoDesdeFotos { crear($0) }
            Section {
                Button("Crear la build sin fotos") {
                    let id = datos.crearBuildVacia()
                    alCrear(id)
                }
            } footer: {
                Text("Nada se crea hasta que guardes las piezas o pulses este botón. Después te sale el menú de la build.")
            }
        }
        .navigationTitle("Build con fotos")
    }
}

/// Una build, con las mismas opciones que «Yo»: equipo, Paragon, sellos y dijes, pericia y daño.
struct BuildDetalle: View {
    @EnvironmentObject var datos: Datos
    let id: UUID
    @State private var perfil: Datos?     // los datos de la build, con las mismas pantallas que mi personaje

    var body: some View {
        if let i = datos.builds.firstIndex(where: { $0.id == id }) {
            List {
                Section("Nombre") { TextField("Nombre", text: $datos.builds[i].nombre) }
                if let perfil {
                    FilasPerfil().environmentObject(perfil)
                }
                if let avisos = datos.builds[i].avisos, !avisos.isEmpty {
                    Section("Notas de la build") {
                        ForEach(avisos, id: \.self) { Text($0).font(.footnote) }
                    }
                }
            }
            .navigationTitle(datos.builds[i].nombre)
            .onAppear {
                if perfil?.perfilBuild != id { perfil = Datos(build: id, padre: datos) }
            }
        }
    }
}

/// Valores que tiene el objeto para una estadística: el afijo o, si no, las gemas.
func valores(_ s: Stat, en o: Objeto?) -> [Double] {
    guard let o else { return [] }
    if let v = o.stats[s] { return [v] }
    let patron = #"^[^0-9a-z+]*(?:\+ ?)?"# + s.patron
    return o.engarces.flatMap { Lector.numeros(patron, en: Lector.normaliza($0)) }
}

extension Stat {
    func conUnidad(_ v: Double) -> String {
        switch self {
        case .multCritico, .multVulnerable, .multTodo, .multFisico, .multFuego:
            return "x\(formato(v))%"
        case .probCritico, .danoCritico, .velAtaque, .velMovimiento, .reutilizacion, .costeRecursos,
             .genRecursos, .barrera, .fortificacion:
            return "\(formato(v))%"
        default:
            return "+\(formato(v))"
        }
    }
}

/// Verde si lo tienes (con tu número), rojo si te falta. El color no compara cantidades.
struct FilaAfijo: View {
    let stat: Stat
    let objeto: Objeto?

    var body: some View {
        LabeledContent(stat.rawValue, value: detalle)
            .foregroundStyle(color)
    }
    private var detalle: String {
        if objeto == nil { return "" }
        let v = valores(stat, en: objeto)
        if v.isEmpty { return "Falta" }
        return v.map { stat.conUnidad($0) }.joined(separator: " + ")
    }
    private var color: Color {
        if objeto == nil { return Color.primary }
        return valores(stat, en: objeto).isEmpty ? Color.red : Color.green
    }
}

struct MetaVista: View {
    @EnvironmentObject var datos: Datos
    let id: UUID
    let ranura: Ranura

    private var meta: Binding<Meta> {
        Binding {
            datos.meta(ranura, en: datos.builds.first { $0.id == id })
        } set: { nueva in
            if let i = datos.builds.firstIndex(where: { $0.id == id }) { datos.builds[i].metas[ranura] = nueva }
        }
    }

    /// Número de la build para un afijo (nil = sin dato).
    private func valorBuild(_ s: Stat) -> Binding<Double?> {
        Binding {
            meta.wrappedValue.valores?[s]
        } set: { v in
            var m = meta.wrappedValue
            var d = m.valores ?? [:]
            if let v { d[s] = v } else { d.removeValue(forKey: s) }
            m.valores = d.isEmpty ? nil : d
            meta.wrappedValue = m
        }
    }

    var body: some View {
        let lista = meta.wrappedValue.prioridades
        let mio = datos.equipo[ranura]
        List {
            Section {
                if mio == nil {
                    Text("No tienes ningún objeto guardado en esta ranura.").font(.footnote)
                }
                ForEach(lista) { s in FilaAfijo(stat: s, objeto: mio) }
                .onMove { meta.wrappedValue.prioridades.move(fromOffsets: $0, toOffset: $1) }
                .onDelete { meta.wrappedValue.prioridades.remove(atOffsets: $0) }
            } header: {
                Text(mio.map { "La build pide · \($0.nombre)" } ?? "La build pide")
            }
            if let o = mio {
                let sobran = Stat.allCases.filter { o.stats[$0] != nil && !lista.contains($0) }
                if !sobran.isEmpty {
                    Section("Tienes y la build no pide") {
                        ForEach(sobran) { s in
                            LabeledContent(s.rawValue, value: s.conUnidad(o.stats[s]!)).foregroundStyle(.secondary)
                        }
                    }
                }
            }
            if !lista.isEmpty {
                Section {
                    ForEach(lista) { s in
                        LabeledContent(s.rawValue) {
                            TextField("—", value: valorBuild(s), format: .number)
                                .keyboardType(.decimalPad)
                                .multilineTextAlignment(.trailing)
                                .frame(maxWidth: 120)
                        }
                    }
                } header: {
                    Text("Números de la build")
                } footer: {
                    Text("Salen solos si añades la pieza con foto. Aquí puedes escribirlos o corregirlos para que la comparación los muestre igual que los tuyos. Déjalo vacío si no los sabes.")
                }
            }
            Section("Aspecto o único que quiero") {
                if let ingles = meta.wrappedValue.poderIngles {
                    Text("En la web: \(ingles)")
                }
                if let t = meta.wrappedValue.poderTexto, !t.isEmpty {
                    Text(t).font(.footnote)
                }
                TextField("Nombre o texto", text: meta.poder, axis: .vertical)
                if let o = datos.equipo[ranura], !meta.wrappedValue.poder.isEmpty {
                    let puesto = Comparador.tienePoder(o, meta.wrappedValue.poder)
                    Text(puesto ? "Lo llevas puesto" : "Te falta").foregroundStyle(puesto ? Color.green : Color.red)
                }
            }
            if !meta.wrappedValue.engarces.isEmpty {
                Section("Engarces de la build") {
                    ForEach(Array(meta.wrappedValue.engarces.enumerated()), id: \.offset) { Text($0.element) }
                        .onDelete { meta.wrappedValue.engarces.remove(atOffsets: $0) }
                }
            }
            Section("Añadir") {
                ForEach(Stat.allCases.filter { !lista.contains($0) }) { s in
                    Button(s.rawValue) { meta.wrappedValue.prioridades.append(s) }
                }
            }
        }
        .navigationTitle(ranura.rawValue)
        .toolbar { EditButton() }
    }
}

struct MezclarBuilds: View {
    @EnvironmentObject var datos: Datos
    @Environment(\.dismiss) private var cerrar
    @State private var elegidas: [UUID] = []

    var body: some View {
        List {
            Section("Toca en orden de preferencia: la primera desempata") {
                ForEach(datos.builds) { b in
                    Button {
                        if let i = elegidas.firstIndex(of: b.id) { elegidas.remove(at: i) } else { elegidas.append(b.id) }
                    } label: {
                        LabeledContent(b.nombre, value: elegidas.firstIndex(of: b.id).map { "\($0 + 1)º" } ?? "")
                    }
                }
            }
            Button("Crear mixta") {
                datos.mezclar(elegidas.compactMap { id in datos.builds.first { $0.id == id } })
                cerrar()
            }
            .disabled(elegidas.count < 2)
        }
        .navigationTitle("Build mixta")
    }
}

struct CompararBuilds: View {
    @EnvironmentObject var datos: Datos
    @State private var a = 0
    @State private var b = 1
    var body: some View {
        List {
            Picker("Build A", selection: $a) { opciones }
            Picker("Build B", selection: $b) { opciones }
            if datos.builds.indices.contains(a), datos.builds.indices.contains(b) {
                ForEach(Ranura.allCases) { r in diferencias(r) }
            }
        }
        .navigationTitle("A frente a B")
    }
    @ViewBuilder private func diferencias(_ r: Ranura) -> some View {
        let ma = datos.meta(r, en: datos.builds[a]), mb = datos.meta(r, en: datos.builds[b])
        let soloA = ma.prioridades.filter { !mb.prioridades.contains($0) }
        let soloB = mb.prioridades.filter { !ma.prioridades.contains($0) }
        if !soloA.isEmpty || !soloB.isEmpty || ma.poder != mb.poder || ma.engarces != mb.engarces {
            Section(r.rawValue) {
                ForEach(soloA) { Text("Solo A: \($0.rawValue)") }
                ForEach(soloB) { Text("Solo B: \($0.rawValue)") }
                if ma.poder != mb.poder {
                    Text("Poder A: \(ma.poder.isEmpty ? "—" : ma.poder)")
                    Text("Poder B: \(mb.poder.isEmpty ? "—" : mb.poder)")
                }
                if ma.engarces != mb.engarces {
                    Text("Engarces A: \(ma.engarces.joined(separator: "; "))")
                    Text("Engarces B: \(mb.engarces.joined(separator: "; "))")
                }
            }
        }
    }
    private var opciones: some View {
        ForEach(datos.builds.indices, id: \.self) { Text(datos.builds[$0].nombre).tag($0) }
    }
}

/// Prueba para saber qué texto entrega la web de la build dentro del iPhone.
struct BuildVista: View {
    @EnvironmentObject var datos: Datos
    @State private var aviso = ""
    @AppStorage("enlace") private var enlace = "https://d4builds.gg/builds/whirlwind-barbarian-endgame/?var=1"
    @State private var web = WKWebView()
    @State private var texto = ""

    var body: some View {
        VStack {
                TextField("Enlace de la build", text: $enlace)
                    .textFieldStyle(.roundedBorder).textInputAutocapitalization(.never).autocorrectionDisabled()
                HStack {
                    Button("Cargar") { if let u = URL(string: enlace) { texto = ""; web.load(URLRequest(url: u)) } }
                    Button("Crear build") {
                        web.evaluateJavaScript("document.documentElement.outerHTML") { h, _ in
                            let html = h as? String ?? ""
                            if ImportadorOPGG.esDeOPGG(html) {
                                aviso = datos.importarOPGG(html)
                            } else {
                                web.evaluateJavaScript("document.body.innerText") { r, _ in
                                    aviso = datos.importar(r as? String ?? "")
                                }
                            }
                        }
                    }
                    Button("Extraer texto") {
                        web.evaluateJavaScript("document.body.innerText") { r, _ in texto = r as? String ?? "" }
                    }
                    Button("Extraer HTML") {
                        web.evaluateJavaScript("document.documentElement.outerHTML") { r, _ in texto = r as? String ?? "" }
                    }
                    if !texto.isEmpty { ShareLink("Compartir", item: texto) }
                }
                .buttonStyle(.bordered)
                if !aviso.isEmpty { Text(aviso).font(.footnote) }
                NavegadorVista(web: web)
            }
        .padding(.horizontal)
        .navigationTitle("Desde enlace")
    }
}

struct NavegadorVista: UIViewRepresentable {
    let web: WKWebView
    func makeUIView(context: Context) -> WKWebView { web }
    func updateUIView(_ uiView: WKWebView, context: Context) {}
}

struct Camara: UIViewControllerRepresentable {
    let alCapturar: (UIImage) -> Void
    @Environment(\.dismiss) private var cerrar

    func makeUIViewController(context: Context) -> UIImagePickerController {
        let p = UIImagePickerController()
        p.sourceType = UIImagePickerController.isSourceTypeAvailable(.camera) ? .camera : .photoLibrary
        p.delegate = context.coordinator
        return p
    }
    func updateUIViewController(_ c: UIImagePickerController, context: Context) {}
    func makeCoordinator() -> Coordinador { Coordinador(self) }

    final class Coordinador: NSObject, UIImagePickerControllerDelegate, UINavigationControllerDelegate {
        let vista: Camara
        init(_ v: Camara) { vista = v }
        func imagePickerController(_ p: UIImagePickerController,
                                   didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]) {
            if let img = info[.originalImage] as? UIImage { vista.alCapturar(img) }
            vista.cerrar()
        }
        func imagePickerControllerDidCancel(_ p: UIImagePickerController) { vista.cerrar() }
    }
}
