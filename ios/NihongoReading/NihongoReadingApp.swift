import SwiftUI

@main
struct NihongoReadingApp: App {
    @StateObject private var settings = AppSettings()
    @StateObject private var library = LibraryStore()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(settings)
                .environmentObject(library)
                .preferredColorScheme(.light)
        }
    }
}
