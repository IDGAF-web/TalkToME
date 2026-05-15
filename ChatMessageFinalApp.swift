import SwiftUI
import FirebaseCore

class AppDelegate: NSObject, UIApplicationDelegate {
    func application(_ application: UIApplication,
                     didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey : Any]? = nil) -> Bool {
        FirebaseApp.configure()
        return true
    }
}

@main
struct ChatMessageFinalApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) var delegate
    @StateObject var authViewModel = AuthViewModel()
    @StateObject private var onlineManager = OnlineStatusManager()
    @StateObject private var themeManager = ThemeManager()

    @Environment(\.scenePhase) private var scenePhase

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(authViewModel)
                .environmentObject(themeManager)
                .preferredColorScheme(
                    themeManager.isDark ? .dark : .light
                )

                .transaction { tx in
                    tx.animation = nil // ❗ ОТКЛЮЧАЕМ МИГАНИЕ
                }
                .onAppear {
                    // Сразу ставим онлайн
                    onlineManager.goOnline()
                }
                .onChange(of: scenePhase) { newPhase in
                    switch newPhase {
                    case .active:
                        onlineManager.goOnline()   // снова онлайн
                    case .inactive, .background:
                        onlineManager.goOffline()  // оффлайн + lastSeen
                    @unknown default:
                        break
                    }
                }
        }
    }
}


