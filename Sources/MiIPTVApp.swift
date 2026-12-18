import SwiftUI

@main
struct MiIPTVApp: App {
    var body: some Scene {
        WindowGroup {
            ZStack {
                Color.black.ignoresSafeArea()
                PlayerShell()
                    .ignoresSafeArea(.container, edges: .bottom)
            }
            .statusBarHidden(true)
            .persistentSystemOverlays(.hidden)
        }
    }
}

/// Envuelve el controlador UIKit (WebView transparente + capa de vídeo) para SwiftUI.
struct PlayerShell: UIViewControllerRepresentable {
    func makeUIViewController(context: Context) -> MainViewController { MainViewController() }
    func updateUIViewController(_ uiViewController: MainViewController, context: Context) {}
}
