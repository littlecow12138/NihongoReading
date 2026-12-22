import SwiftUI
import UIKit

@main
struct NihongoReadingApp: App {
    @StateObject private var settings = AppSettings()
    @StateObject private var library = LibraryStore()

    init() {
        Self.paintWindowsWithHomeBackground()
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(settings)
                .environmentObject(library)
                .preferredColorScheme(.light)
                .background(Theme.washi.ignoresSafeArea())
                .onAppear {
                    Self.paintWindowsWithHomeBackground()
                }
        }
    }

    private static func paintWindowsWithHomeBackground() {
        let color = UIColor(named: "LaunchBackground")
            ?? UIColor(red: 243 / 255, green: 235 / 255, blue: 221 / 255, alpha: 1)
        UIWindow.appearance().backgroundColor = color
        for scene in UIApplication.shared.connectedScenes {
            guard let windowScene = scene as? UIWindowScene else { continue }
            for window in windowScene.windows {
                window.backgroundColor = color
                window.rootViewController?.view.backgroundColor = color
            }
        }
    }
}
