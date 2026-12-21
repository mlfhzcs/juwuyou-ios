import SwiftUI

@main
struct VIPVideoApp: App {
    @StateObject private var sourceManager = SourceManager.shared

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(sourceManager)
                .preferredColorScheme(.dark)
        }
    }
}

