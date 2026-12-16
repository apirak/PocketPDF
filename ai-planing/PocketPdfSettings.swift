import SwiftUI
import AppKit

// In the App scene use Settings { PocketPdfSettings() }.
struct PocketPdfSettings: View {
    private static let presets = ["Low Size", "Balanced", "High Quality", "Custom"]
    @AppStorage("quality") private var quality = 1
    @AppStorage("customDPI") private var dpi = 144.0
    @AppStorage("customJPEG") private var jpeg = 75.0
    @AppStorage("outputBookmark") private var bookmark = Data()
    @AppStorage("outputName") private var folder = "Downloads"
    @State private var failed = false

    var body: some View {
        Form {
            Section("Compression") {
                Picker("Quality", selection: $quality) {
                    ForEach(Self.presets.indices, id: \.self) { index in
                        Text(Self.presets[index]).tag(index)
                    }
                }
                if quality == 3 {
                    Slider(value: $dpi, in: 72...240, step: 1) {
                        Text("Resolution (\(Int(dpi)) DPI)")
                    }
                    Slider(value: $jpeg, in: 30...95, step: 1) {
                        Text("JPEG quality (\(Int(jpeg))%)")
                    }
                } else {
                    LabeledContent("Resolution", value: "\([96,144,200][quality]) DPI")
                    LabeledContent("JPEG quality", value: "\([55,75,88][quality])%")
                }
            }
            Section("Output") {
                LabeledContent("Save to") {
                    Text(folder).lineLimit(1).truncationMode(.middle)
                    Button("Choose…") {
                        let panel = NSOpenPanel()
                        panel.canChooseFiles = false
                        panel.canChooseDirectories = true
                        panel.canCreateDirectories = true
                        guard panel.runModal() == .OK, let url = panel.url else { return }
                        let scoped = url.startAccessingSecurityScopedResource()
                        defer { if scoped { url.stopAccessingSecurityScopedResource() } }
                        do {
                            bookmark = try url.bookmarkData(options: .withSecurityScope,
                                includingResourceValuesForKeys: nil, relativeTo: nil)
                            folder = url.lastPathComponent
                        } catch { failed = true }
                    }
                }
            }
        }
        .formStyle(.grouped)
        .frame(width: 440, height: 320)
        .alert("Couldn’t save folder access", isPresented: $failed) { Button("OK") {} }
    }
}
