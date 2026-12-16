import SwiftUI
import UniformTypeIdentifiers

func choosePDFs(multiple: Bool = true) -> [URL] {
    let panel = NSOpenPanel()
    panel.allowedContentTypes = [.pdf]
    panel.allowsMultipleSelection = multiple
    return panel.runModal() == .OK ? panel.urls : []
}

struct ContentView: View {
    @ObservedObject var batch: Batch
    @Binding var showsSettings: Bool
    @State private var isDropTarget = false

    @State private var isFlipped = false
    @State private var flipCount = 0
    @State private var window: NSWindow?
    /// The height to return to after Settings closes.
    @State private var mainHeight: CGFloat?
    /// How far the window moved up to fit the Settings side above the bottom of the screen.
    @State private var lift: CGFloat = 0
    @State private var turn: CardTurn?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack(alignment: .top) {
            card(main)
                .overlay(alignment: .topTrailing) { settingsButton }
                .modifier(FlipSide(angle: isFlipped ? 180 : 0, isSettings: false, isVisible: !showsSettings, turn: turn))
            card(settings)
                .modifier(FlipSide(angle: isFlipped ? 0 : -180, isSettings: true, isVisible: showsSettings, turn: turn))
        }
        // Fills the window, so a turning card isn't clipped to its own height.
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .ignoresSafeArea()
        .frame(minWidth: 380, minHeight: 300)
        .containerBackground(.clear, for: .window)
        .windowFullScreenBehavior(.disabled)
        .windowMinimizeBehavior(.disabled)
        .background(WindowReader { window in
            window.standardWindowButton(.miniaturizeButton)?.isHidden = true
            window.standardWindowButton(.zoomButton)?.isHidden = true
            self.window = window
        })
        .onChange(of: showsSettings) { flip() }
        .onReceive(batch.$files) { files in
            if !files.isEmpty { showsSettings = false }
        }
        .alert("Couldn’t Save PDF", isPresented: hasSaveFailure, presenting: batch.saveFailure) { _ in
            Button("OK") {}
        } message: {
            Text("“\($0.file)” couldn’t be saved to “\($0.folder)”. Choose another folder in Settings, then try again.")
        }
        .onReceive(batch.$phase) { phase in
            guard case .problem(let problem) = phase else { return }
            showsSettings = false
            NSAccessibility.post(element: NSApp as Any, notification: .announcementRequested, userInfo: [
                .announcement: "\(problem.title), \(currentFile). \(problem.spokenAdvice)",
                .priority: NSAccessibilityPriorityLevel.high.rawValue,
            ])
        }
    }

    /// Draws the window's surface, so that it turns together with its content.
    private func card(_ content: some View) -> some View {
        content
            .padding(.top, 28)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Color(nsColor: .windowBackgroundColor), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    private var settingsButton: some View {
        Button { showsSettings = true } label: {
            Label("Settings", systemImage: "gearshape").labelStyle(.iconOnly).font(.title3).padding(6).contentShape(Rectangle())
        }
        .buttonStyle(.borderless)
        .help("Settings")
        .padding(4)
    }

    /// Turns the card over. The Settings side is tall enough to show every setting without scrolling.
    private func flip() {
        guard let window else {
            isFlipped = showsSettings
            return
        }
        let main = mainHeight ?? window.frame.height
        mainHeight = main
        // The clear window takes the taller size for the whole turn, and the card grows or shrinks inside it.
        if showsSettings { setHeight(max(main, 410), of: window) }
        turn = CardTurn(mainHeight: main, settingsHeight: window.frame.height)
        // The shadow and close button belong to the window and can't turn with the card.
        window.hasShadow = false
        window.standardWindowButton(.closeButton)?.alphaValue = 0
        flipCount += 1
        let current = flipCount
        withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.6)) {
            isFlipped = showsSettings
        } completion: {
            guard current == flipCount else { return }
            if !showsSettings {
                setHeight(main, of: window)
                mainHeight = nil
            }
            turn = nil
            window.hasShadow = true
            window.standardWindowButton(.closeButton)?.animator().alphaValue = 1
        }
    }

    private func setHeight(_ height: CGFloat, of window: NSWindow) {
        var frame = window.frame
        let y = frame.maxY - height
        if height < frame.height {
            frame.origin.y = y - lift
            lift = 0
        } else if height > frame.height {
            frame.origin.y = max(y, window.screen?.visibleFrame.minY ?? y)
            lift = frame.origin.y - y
        }
        frame.size.height = height
        window.setFrame(frame, display: true)
    }

    private var settings: some View {
        VStack(spacing: 0) {
            SettingsView()
            HStack {
                Spacer()
                Button("Done") { showsSettings = false }
                    .keyboardShortcut(.cancelAction)
            }
            .padding()
        }
    }

    private var main: some View {
        VStack(spacing: 12) {
            switch batch.phase {
            case .idle:
                dropZone
            case .checking, .compressing:
                progress
                resultList
            case .problem(let problem):
                problemStatus(problem)
                resultList
            case .finished:
                resultList
            }
            if batch.phase != .idle {
                Divider()
                HStack { footer }
            }
        }
        .padding()
    }

    private var hasSaveFailure: Binding<Bool> {
        Binding { batch.saveFailure != nil } set: { if !$0 { batch.saveFailure = nil } }
    }

    private var currentFile: String { batch.files[batch.index].lastPathComponent }

    private var dropZone: some View {
        VStack(spacing: 8) {
            VStack(spacing: 2) {
                Image(systemName: "arrow.down").font(.system(size: 28, weight: .semibold))
                Image(systemName: "folder.fill").font(.system(size: 64))
            }
            .foregroundStyle(.mint)
            .accessibilityHidden(true)
            Text(isDropTarget ? "Release to compress" : "Drop PDFs here").font(.title2.weight(.semibold))
            Button("Choose PDFs…") { batch.start(choosePDFs()) }
                .buttonStyle(.link)
                .keyboardShortcut(.defaultAction)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(isDropTarget ? Color.accentColor.opacity(0.12) : .clear, in: RoundedRectangle(cornerRadius: 12))
        .overlay {
            RoundedRectangle(cornerRadius: 12)
                .strokeBorder(isDropTarget ? Color.accentColor : .secondary, style: StrokeStyle(lineWidth: 1.5, dash: [5, 4]))
        }
        .contentShape(Rectangle())
        .dropDestination(for: URL.self) { urls, _ in
            let files = urls.filter(\.isFileURL)
            // Disabling the hidden side doesn't stop it from accepting drops.
            guard !showsSettings, batch.canStart, !files.isEmpty else { return false }
            isDropTarget = false
            batch.start(files)
            return true
        } isTargeted: { isDropTarget = $0 }
    }

    private var progress: some View {
        var fraction: Double?
        var pages = " "
        if case .compressing(let done, let pageCount) = batch.phase {
            fraction = Double(done) / Double(pageCount)
            pages = "\(done) / \(pageCount) pages"
        }
        let title = "\(batch.phase == .checking ? "Checking" : "Compressing") \(currentFile)"
        return VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(title).fontWeight(.semibold).lineLimit(1).truncationMode(.middle).help(currentFile)
                Spacer()
                Text("File \(batch.index + 1) of \(batch.files.count)").foregroundStyle(.secondary).fixedSize()
            }
            ProgressView(value: fraction)
                .progressViewStyle(.linear)
                // A reused bar keeps its indeterminate animation after it gets a value.
                .id(fraction == nil)
                .accessibilityLabel(title)
            Text(pages).font(.callout).foregroundStyle(.secondary)
        }
        .monospacedDigit()
    }

    private func problemStatus(_ problem: Batch.Problem) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Label(problem.title, systemImage: "exclamationmark.triangle.fill")
                    .fontWeight(.semibold)
                    .symbolRenderingMode(.multicolor)
                    .fixedSize()
                Spacer()
                Text(currentFile).foregroundStyle(.secondary).lineLimit(1).truncationMode(.middle).help(currentFile)
            }
            Text(problem.advice).font(.callout).foregroundStyle(.secondary).accessibilityLabel(problem.spokenAdvice)
        }
        .accessibilityElement(children: .combine)
    }

    private var resultList: some View {
        ScrollView {
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 150), alignment: .top)], spacing: 12) {
                ForEach(batch.results, id: \.url) { result in
                    let url = result.url
                    VStack(spacing: 4) {
                        Image(nsImage: NSWorkspace.shared.icon(for: .pdf)).resizable().frame(width: 56, height: 56)
                        Text(url.lastPathComponent).lineLimit(2).truncationMode(.middle).multilineTextAlignment(.center)
                        Text(result.sizes.summary).font(.callout).foregroundStyle(.secondary)
                    }
                    .padding(6)
                    .frame(maxWidth: .infinity)
                    .contentShape(Rectangle())
                    .help(url.lastPathComponent)
                    .onDrag { NSItemProvider(object: url as NSURL) }
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("\(url.lastPathComponent), \(result.sizes.spokenDescription)")
                    .accessibilityHint("Drag into another app to attach this PDF, or use Show in Finder")
                }
            }
        }
        .frame(maxHeight: .infinity)
    }

    @ViewBuilder private var footer: some View {
        switch batch.phase {
        case .idle:
            EmptyView()
        case .checking, .compressing:
            Text(batch.quality.name).foregroundStyle(.secondary)
            Spacer()
            Button("Cancel") { batch.stop() }
                .keyboardShortcut(.cancelAction)
        case .problem(let problem):
            if batch.hasNextFile && problem != .diskFull {
                Button("Cancel") { batch.stop() }
                    .keyboardShortcut(.cancelAction)
                Button("Skip File") { batch.skipFile() }
            } else {
                Button(batch.results.isEmpty ? "Done" : "Keep Results") { batch.stop() }
            }
            Spacer()
            recoveryButton(problem).keyboardShortcut(.defaultAction)
        case .finished:
            Button("Show in Finder") { batch.showInFinder() }
            Spacer()
            Button("Clear") { batch.clear() }
        }
    }

    /// Custom can already be at or below Low Size.
    private func lowSizeCanHelp(with problem: Batch.Problem) -> Bool {
        let (current, low) = (batch.settings, Quality.lowSize.settings)
        return current.dpi > low.dpi || (problem != .pageTooLarge && current.jpegQuality > low.jpegQuality)
    }

    private var replaceButton: some View {
        Button("Replace PDF…") {
            if let url = choosePDFs(multiple: false).first { batch.replaceFile(with: url) }
        }
    }

    @ViewBuilder private func recoveryButton(_ problem: Batch.Problem) -> some View {
        switch problem {
        case .locked, .notPDF, .unreadable:
            replaceButton
        case .originalSmaller, .pageTooLarge:
            if lowSizeCanHelp(with: problem) {
                Button("Try Low Size") { batch.retry(quality: .lowSize) }
            } else {
                replaceButton
            }
        case .diskFull:
            Button("Retry") { batch.retry() }
        }
    }
}

/// The card's height on each side during a turn.
private struct CardTurn {
    let mainHeight: CGFloat
    let settingsHeight: CGFloat
}

/// Turns a view around the vertical axis and hides it while its back faces the user.
private struct FlipSide: ViewModifier, Animatable {
    var angle: Double
    let isSettings: Bool
    let isVisible: Bool
    let turn: CardTurn?

    var animatableData: Double {
        get { angle }
        set { angle = newValue }
    }

    /// Follows the angle: the main side turns from 0 to 180 degrees and the Settings side from -180 to 0.
    private var height: CGFloat? {
        guard let turn else { return nil }
        let progress = (isSettings ? angle + 180 : angle) / 180
        return turn.mainHeight + (turn.settingsHeight - turn.mainHeight) * progress
    }

    func body(content: Content) -> some View {
        content
            .frame(height: height)
            .rotation3DEffect(.degrees(angle), axis: (x: 0, y: 1, z: 0), perspective: 0.35)
            // Moves the card back while it turns, so its near edge stays inside the window.
            .scaleEffect(1 - 0.18 * abs(sin(angle * .pi / 180)))
            .opacity(abs(angle) < 90 ? 1 : 0)
            .disabled(!isVisible)
            .allowsHitTesting(isVisible)
            .accessibilityHidden(!isVisible)
    }
}

private struct WindowReader: NSViewRepresentable {
    let onWindow: (NSWindow) -> Void

    func makeNSView(context: Context) -> NSView {
        let view = NSView()
        DispatchQueue.main.async { view.window.map(onWindow) }
        return view
    }

    func updateNSView(_ view: NSView, context: Context) {}
}

private nonisolated extension Batch.Sizes {
    var summary: String {
        "\(original.formatted(.byteCount(style: .file))) → \(copy.formatted(.byteCount(style: .file)))"
    }

    var spokenDescription: String {
        "\(copy.formatted(.byteCount(style: .file))), original \(original.formatted(.byteCount(style: .file)))"
    }
}

private extension Batch.Problem {
    var title: String {
        switch self {
        case .locked: "Password required"
        case .notPDF: "Not a PDF"
        case .unreadable: "Cannot read PDF"
        case .pageTooLarge: "Page too large"
        case .originalSmaller: "Original is smaller"
        case .diskFull: "Disk full"
        }
    }

    /// Replaces the arrow between the sizes with words.
    var spokenAdvice: String {
        if case .originalSmaller(let sizes) = self { "Copy discarded. \(sizes.spokenDescription)" } else { advice }
    }

    var advice: String {
        switch self {
        case .locked: "Choose an unlocked copy"
        case .notPDF: "Select a PDF document"
        case .unreadable: "Select a valid copy"
        case .pageTooLarge: "Use a lower resolution or another PDF"
        case .originalSmaller(let sizes): "\(sizes.summary) · Copy discarded"
        case .diskFull: "Free up space to continue"
        }
    }
}

#Preview {
    ContentView(batch: Batch(), showsSettings: .constant(false))
}
