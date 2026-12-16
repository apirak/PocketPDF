import SwiftUI

@main struct MyApp: App {
    @StateObject private var batch = Batch()
    @State private var showsSettings = false

    var body: some Scene {
        Window("PocketPDF", id: "main") {
            ContentView(batch: batch, showsSettings: $showsSettings)
        }
        .windowStyle(.hiddenTitleBar)
        .defaultSize(width: 440, height: 380)
        .commands {
            CommandGroup(replacing: .appSettings) {
                Button("Settings…") { showsSettings = true }
                    .keyboardShortcut(",")
            }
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
            #if DEBUG
            CommandMenu("Simulate") {
                Picker("Error on Last File", selection: $batch.simulatedError) {
                    Text("None").tag(Batch.SimulatedError?.none)
                    ForEach(Batch.SimulatedError.allCases, id: \.self) {
                        Text($0.rawValue).tag(Optional($0))
                    }
                }
                .pickerStyle(.inline)
            }
            #endif
        }
    }
}
