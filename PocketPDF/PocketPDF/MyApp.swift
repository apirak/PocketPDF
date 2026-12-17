import SwiftUI

@main struct MyApp: App {
    @StateObject private var batch = Batch()

    var body: some Scene {
        Window("PocketPDF", id: "main") {
            ContentView(batch: batch)
        }
        .windowStyle(.hiddenTitleBar)
        .defaultSize(width: 440, height: 404)
        .commands {
            CommandGroup(replacing: .newItem) {
                Button("Open…") { batch.start(choosePDFs()) }
                    .keyboardShortcut("o")
                    .disabled(!batch.canStart)
                Divider()
                Button("Show in Finder") { batch.showInFinder() }
                    .disabled(batch.phase != .finished)
                Button("Clear") { batch.clear() }
                    .disabled(batch.phase != .finished)
            }
        }

        Settings { SettingsView() }
    }
}
