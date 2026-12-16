import SwiftUI

enum Quality: Int, CaseIterable {
    case lowSize, balanced, high, custom

    struct Settings: Equatable {
        var dpi: Double
        /// From 0 to 1.
        var jpegQuality: Double
    }

    static let key = "quality"
    static let customDPIKey = "customDPI"
    static let customJPEGKey = "customJPEG"

    static var current: Quality {
        UserDefaults.standard.object(forKey: key).flatMap { $0 as? Int }.flatMap(Quality.init) ?? .balanced
    }

    var name: String {
        switch self {
        case .lowSize: "Low Size"
        case .balanced: "Balanced"
        case .high: "High Quality"
        case .custom: "Custom"
        }
    }

    var settings: Settings {
        switch self {
        case .lowSize: Settings(dpi: 96, jpegQuality: 0.55)
        case .balanced: Settings(dpi: 144, jpegQuality: 0.75)
        case .high: Settings(dpi: 200, jpegQuality: 0.88)
        case .custom:
            Settings(
                dpi: UserDefaults.standard.object(forKey: Self.customDPIKey) as? Double ?? Self.balanced.settings.dpi,
                jpegQuality: (UserDefaults.standard.object(forKey: Self.customJPEGKey) as? Double).map { $0 / 100 } ?? Self.balanced.settings.jpegQuality
            )
        }
    }
}

/// The folder that receives results: Downloads unless the user chose another one.
enum OutputFolder {
    static let bookmarkKey = "outputBookmark"
    static let nameKey = "outputName"

    static var name: String { UserDefaults.standard.string(forKey: nameKey) ?? "Downloads" }

    /// Starts security-scoped access for a chosen folder. The caller stops it.
    static func open() throws -> URL {
        guard let bookmark = UserDefaults.standard.data(forKey: bookmarkKey), !bookmark.isEmpty else {
            // The sandbox returns a symlink inside the container. Other apps need the real path.
            return try FileManager.default.url(for: .downloadsDirectory, in: .userDomainMask, appropriateFor: nil, create: false)
                .resolvingSymlinksInPath()
        }
        var isStale = false
        let url = try URL(resolvingBookmarkData: bookmark, options: .withSecurityScope, relativeTo: nil, bookmarkDataIsStale: &isStale)
        // The bookmark follows a folder into the Trash, where results would be lost.
        guard !url.pathComponents.contains(where: { $0 == ".Trash" || $0 == ".Trashes" }) else { throw CocoaError(.fileNoSuchFile) }
        guard url.startAccessingSecurityScopedResource() else { throw CocoaError(.fileWriteNoPermission) }
        if isStale { try? save(url) }
        return url
    }

    static func save(_ url: URL) throws {
        let bookmark = try url.bookmarkData(options: .withSecurityScope, includingResourceValuesForKeys: nil, relativeTo: nil)
        UserDefaults.standard.set(bookmark, forKey: bookmarkKey)
        UserDefaults.standard.set(url.lastPathComponent, forKey: nameKey)
    }
}

struct SettingsView: View {
    @AppStorage(Quality.key) private var quality = Quality.balanced
    @AppStorage(Quality.customDPIKey) private var dpi = 144.0
    @AppStorage(Quality.customJPEGKey) private var jpeg = 75.0
    @AppStorage(OutputFolder.nameKey) private var folder = "Downloads"
    @State private var failed = false

    var body: some View {
        Form {
            Section("Compression") {
                Picker("Quality", selection: $quality) {
                    ForEach(Quality.allCases, id: \.self) { Text($0.name) }
                }
                switch quality {
                case .custom:
                    Slider(value: $dpi, in: 72...240) { Text("Resolution (\(Int(dpi)) DPI)") }
                        .accessibilityValue("\(Int(dpi)) DPI")
                    Slider(value: $jpeg, in: 30...95) { Text("JPEG quality (\(Int(jpeg))%)") }
                        .accessibilityValue("\(Int(jpeg))%")
                default:
                    LabeledContent("Resolution", value: "\(Int(quality.settings.dpi)) DPI")
                    LabeledContent("JPEG quality", value: quality.settings.jpegQuality.formatted(.percent))
                }
            }
            Section("Output") {
                LabeledContent("Save to") {
                    Text(folder).lineLimit(1).truncationMode(.middle)
                    Button("Choose…", action: chooseFolder)
                        .accessibilityLabel("Choose output folder")
                }
            }
        }
        .formStyle(.grouped)
        .scrollContentBackground(.hidden)
        .alert("Couldn’t Save Folder Access", isPresented: $failed) {
            Button("OK") {}
        } message: {
            Text("Choose the folder again, or choose a different one.")
        }
    }

    private func chooseFolder() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.canCreateDirectories = true
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do { try OutputFolder.save(url) } catch { failed = true }
    }
}
