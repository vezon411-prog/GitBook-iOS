import SwiftUI

@main
struct GitBookApp: App {
    @StateObject private var catalog = CatalogCoordinator()
    @StateObject private var engagement = UserEngagementStore()
    @StateObject private var translator = TranslationCenter()

    init() {
        GBTheme.configureSystemBarsOnce()
    }

    private var preferredColorScheme: ColorScheme? {
        switch engagement.appearance {
        case .system: return nil
        case .light: return .light
        case .dark: return .dark
        }
    }

    var body: some Scene {
        WindowGroup {
            RootTabShellView(
                catalog: catalog,
                engagement: engagement,
                translator: translator
            )
            .background {
                TranslationHostView(center: translator)
            }
            .preferredColorScheme(preferredColorScheme)
        }
    }
}
