import SwiftUI
import Combine

final class ThemeManager: ObservableObject {

    @AppStorage("isDarkMode") private var storedDark = false
    @Published var isDark: Bool

    init() {
        // Читаем напрямую из UserDefaults
        let saved = UserDefaults.standard.bool(forKey: "isDarkMode")
        _isDark = Published(initialValue: saved)
    }

    func set(_ value: Bool) {
        storedDark = value
        isDark = value
    }
}
