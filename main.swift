// Intercambio: ventana para ver, comprobar y usar la carpeta comun del Mac.
import AppKit
import ServiceManagement
import SwiftUI
import UniformTypeIdentifiers

let carpeta = "/Users/Shared/Intercambio"
let servicio = "local.intercambio.permisos"

func recurso(_ nombre: String) -> String {
    Bundle.main.resourceURL!.appendingPathComponent(nombre).path
}

func ejecutar(_ programa: String, _ argumentos: [String]) -> (ok: Bool, texto: String) {
    let p = Process(), tubo = Pipe()
    p.executableURL = URL(fileURLWithPath: programa)
    p.arguments = argumentos
    p.standardOutput = tubo
    p.standardError = tubo
    do { try p.run() } catch { return (false, error.localizedDescription) }
    let datos = tubo.fileHandleForReading.readDataToEndOfFile()
    p.waitUntilExit()
    return (p.terminationStatus == 0, String(decoding: datos, as: UTF8.self))
}

func servicioActivo() -> Bool { ejecutar("/bin/launchctl", ["print", "system/\(servicio)"]).ok }

func carpetaLista() -> Bool {
    var esCarpeta: ObjCBool = false
    return FileManager.default.fileExists(atPath: carpeta, isDirectory: &esCarpeta) && esCarpeta.boolValue
        && FileManager.default.isWritableFile(atPath: carpeta)
}

/// Prueba real: crea un archivo bloqueado y espera a que el servicio lo abra.
func probarPermisos() -> Bool {
    let fm = FileManager.default
    let ruta = carpeta + "/.prueba-" + UUID().uuidString
    guard fm.createFile(atPath: ruta, contents: Data(), attributes: [.posixPermissions: 0o600]) else { return false }
    defer { try? fm.removeItem(atPath: ruta) }
    for _ in 0..<30 {
        Thread.sleep(forTimeInterval: 0.5)
        let modo = (try? fm.attributesOfItem(atPath: ruta))?[.posixPermissions] as? Int ?? 0
        if modo & 0o666 == 0o666 { return true }
    }
    return false
}

@MainActor final class Modelo: ObservableObject {
    static let comun = Modelo()
    @Published var hayCarpeta = false
    @Published var activo = false
    @Published var alIniciar = false
    @Published var ocupado = false
    @Published var mensaje = ""

    func refrescar() {
        hayCarpeta = carpetaLista()
        activo = servicioActivo()
        alIniciar = SMAppService.mainApp.status == .enabled
    }

    private func enSegundoPlano(_ aviso: String, _ trabajo: @escaping @Sendable () -> String) {
        guard !ocupado else { return }
        ocupado = true
        mensaje = aviso
        Task {
            let texto = await Task.detached { trabajo() }.value
            self.mensaje = texto
            self.ocupado = false
            self.refrescar()
        }
    }

    func comprobar() {
        refrescar()
        guard hayCarpeta, activo else { mensaje = "Falta preparar la carpeta. Pulsa Preparar."; return }
        enSegundoPlano("Comprobando con un archivo de prueba...") {
            probarPermisos() ? "Todo bien: los permisos se abren solos."
                : "El servicio no ha respondido. Pulsa Reparar."
        }
    }

    func preparar() {
        let script = recurso("instalar.sh")
        enSegundoPlano("Preparando...") {
            let r = ejecutar("/usr/bin/osascript", [
                "-e", "on run argv",
                "-e", "do shell script \"/bin/bash \" & quoted form of (item 1 of argv) with administrator privileges",
                "-e", "end run", script,
            ])
            if r.ok { return "Carpeta preparada." }
            return r.texto.contains("-128") ? "Cancelado. No se ha cambiado nada." : "No se ha podido preparar: \(r.texto)"
        }
    }

    func enviar(_ urls: [URL]) {
        let rutas = urls.filter(\.isFileURL).map(\.path)
        guard !rutas.isEmpty else { return }
        refrescar()
        guard hayCarpeta else { mensaje = "Falta preparar la carpeta. Pulsa Preparar."; return }
        guard !ocupado else { mensaje = "Espera a que termine lo anterior y vuelve a soltarlo."; return }
        let script = recurso("enviar.sh")
        enSegundoPlano("Copiando...") {
            let r = ejecutar("/bin/bash", [script, carpeta] + rutas)
            return r.ok ? "Copiado: \(rutas.count) elemento(s)." : "No se ha podido copiar: \(r.texto)"
        }
    }

    func cambiarInicio(_ valor: Bool) {
        do {
            if valor { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
        } catch { mensaje = "No se ha podido cambiar: \(error.localizedDescription)" }
        refrescar()
    }
}

struct Estado: View {
    let bien: Bool, texto: String
    var body: some View {
        Label(texto, systemImage: bien ? "checkmark.circle.fill" : "exclamationmark.triangle.fill")
            .foregroundStyle(bien ? Color.green : Color.orange)
    }
}

struct Ventana: View {
    @ObservedObject var m = Modelo.comun
    @State private var encima = false

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            GroupBox("Carpeta") {
                HStack {
                    Text(carpeta).textSelection(.enabled)
                    Spacer()
                    Button("Abrir carpeta") { NSWorkspace.shared.open(URL(fileURLWithPath: carpeta)) }
                        .disabled(!m.hayCarpeta)
                }.padding(6)
            }
            GroupBox("Estado") {
                VStack(alignment: .leading, spacing: 8) {
                    Estado(bien: m.hayCarpeta, texto: m.hayCarpeta ? "La carpeta existe y puedes usarla" : "La carpeta no está lista")
                    Estado(bien: m.activo, texto: m.activo ? "El arreglo de permisos está activo" : "El arreglo de permisos no está activo")
                    HStack {
                        Button("Comprobar ahora") { m.comprobar() }
                        Button(m.activo && m.hayCarpeta ? "Reparar" : "Preparar") { m.preparar() }
                        if m.ocupado { ProgressView().controlSize(.small) }
                    }.disabled(m.ocupado)
                }.frame(maxWidth: .infinity, alignment: .leading).padding(6)
            }
            GroupBox("Al encender el Mac") {
                VStack(alignment: .leading, spacing: 8) {
                    Text(m.activo ? "No hace falta abrir esta app: el arreglo de permisos arranca solo con el Mac."
                        : "Cuando prepares la carpeta, el arreglo de permisos arrancará solo con el Mac.")
                        .fixedSize(horizontal: false, vertical: true)
                    Toggle("Abrir también esta ventana al iniciar sesión",
                           isOn: Binding(get: { m.alIniciar }, set: { m.cambiarInicio($0) }))
                }.frame(maxWidth: .infinity, alignment: .leading).padding(6)
            }
            Text("Suelta aquí archivos para copiarlos a la carpeta")
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, minHeight: 70)
                .background(RoundedRectangle(cornerRadius: 8)
                    .strokeBorder(encima ? Color.accentColor : Color.secondary.opacity(0.5), style: StrokeStyle(lineWidth: 1.5, dash: [6])))
                .contentShape(Rectangle())
                .dropDestination(for: URL.self) { urls, _ in m.enviar(urls); return true } isTargeted: { encima = $0 }
            HStack {
                Text(m.mensaje).font(.callout).lineLimit(3).textSelection(.enabled)
                Spacer()
                Button("Cerrar") { NSApp.terminate(nil) }.keyboardShortcut("w").disabled(m.ocupado)
            }
        }
        .padding(20)
        .frame(width: 480)
        .onAppear { m.refrescar() }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in m.refrescar() }
    }
}

final class Delegado: NSObject, NSApplicationDelegate {
    func application(_ application: NSApplication, open urls: [URL]) { Modelo.comun.enviar(urls) }
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }
}

struct IntercambioApp: App {
    @NSApplicationDelegateAdaptor(Delegado.self) var delegado
    var body: some Scene {
        Window("Intercambio", id: "principal") { Ventana() }.windowResizability(.contentSize)
    }
}

#if PRUEBA
// Solo para pruebas: estado por consola y captura de la ventana.
MainActor.assumeIsolated {
    _ = NSApplication.shared
    print("carpeta:", carpetaLista(), "servicio:", servicioActivo(), "permisos:", probarPermisos())
    Modelo.comun.refrescar()
    let v = NSHostingView(rootView: Ventana().background(Color(nsColor: .windowBackgroundColor)))
    let w = NSWindow(contentRect: NSRect(origin: .zero, size: v.fittingSize), styleMask: [.titled], backing: .buffered, defer: false)
    w.contentView = v
    v.layoutSubtreeIfNeeded()
    RunLoop.main.run(until: Date().addingTimeInterval(1))
    let rep = v.bitmapImageRepForCachingDisplay(in: v.bounds)!
    v.cacheDisplay(in: v.bounds, to: rep)
    try! rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: CommandLine.arguments[1]))
}
#else
IntercambioApp.main()
#endif
