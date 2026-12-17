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
    @State private var dropSize = CGSize.zero
    @State private var dropPoint: CGPoint?
    @State private var receipt: FileMotion?
    @State private var landings: [URL: ResultLanding] = [:]
    @State private var departure: ResultDeparture?
    @State private var departureOpacity = 1.0
    @State private var dropOpacity = 1.0
    @State private var followsResults = true
    @FocusState private var chooseFocused: Bool
    @FocusState private var clearFocused: Bool
    @State private var restoreChooseFocus = false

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
            card(main, isSettings: false)
                .modifier(FlipSide(angle: isFlipped ? 180 : 0, isSettings: false, isVisible: !showsSettings, turn: turn))
            card(SettingsView(), isSettings: true)
                .modifier(FlipSide(angle: isFlipped ? 0 : -180, isSettings: true, isVisible: showsSettings, turn: turn))
        }
        // Fills the window, so a turning card isn't clipped to its own height.
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .ignoresSafeArea()
        .frame(minWidth: 380, minHeight: 324)
        .containerBackground(.clear, for: .window)
        .windowFullScreenBehavior(.disabled)
        .windowMinimizeBehavior(.disabled)
        .background(WindowReader { window in
            window.standardWindowButton(.closeButton)?.isHidden = true
            window.standardWindowButton(.miniaturizeButton)?.isHidden = true
            window.standardWindowButton(.zoomButton)?.isHidden = true
            self.window = window
        })
        .onChange(of: showsSettings) {
            if showsSettings { finishFileMotion() }
            flip()
        }
        .onChange(of: reduceMotion) { if reduceMotion { finishFileMotion() } }
        .onReceive(batch.$results, perform: resultsChanged)
        .onReceive(batch.$files) { files in
            if !files.isEmpty { showsSettings = false }
        }
        .alert("Couldn’t Save PDF", isPresented: hasSaveFailure, presenting: batch.saveFailure) { _ in
            Button("OK") {}
        } message: {
            Text("“\($0.file)” couldn’t be saved to “\($0.folder)”. Choose another folder in Settings, then try again.")
        }
        .onReceive(batch.$phase) { phase in
            if phase == .checking, batch.phase == .idle {
                beginReceipt()
            }
            if case .problem = phase { receipt = nil }
            if phase == .idle { receipt = nil }
            guard case .problem(let problem) = phase else { return }
            showsSettings = false
            NSAccessibility.post(element: NSApp as Any, notification: .announcementRequested, userInfo: [
                .announcement: "\(problem.title), \(currentFile). \(problem.spokenAdvice)",
                .priority: NSAccessibilityPriorityLevel.high.rawValue,
            ])
        }
    }

    /// Draws the window's surface, so that it turns together with its content.
    private func card(_ content: some View, isSettings: Bool) -> some View {
        VStack(spacing: 0) {
            header(isSettings: isSettings)
            content
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        // Matches the radius of the border that macOS draws around the window.
        .background(Color(nsColor: .windowBackgroundColor), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    private func header(isSettings: Bool) -> some View {
        HStack {
            if isSettings {
                Spacer()
                Button { showsSettings = false } label: {
                    Text("Done")
                        .fontWeight(.semibold)
                        .padding(.horizontal, 14)
                        .frame(height: 36)
                        .background(.quaternary, in: Capsule())
                        .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .keyboardShortcut(.cancelAction)
            } else {
                headerButton("Close", systemImage: "xmark") { window?.close() }
                Spacer()
                headerButton("Settings", systemImage: "gearshape") { showsSettings = true }
            }
        }
        .overlay { Text("Pocket PDF").font(.headline).accessibilityAddTraits(.isHeader) }
        .padding([.top, .horizontal], 10)
        .frame(height: 52, alignment: .top)
        .contentShape(Rectangle())
        // The header is taller than the system's draggable title bar.
        .gesture(WindowDragGesture())
    }

    private func headerButton(_ title: String, systemImage: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(.system(size: 14, weight: .semibold))
                .frame(width: 36, height: 36)
                .background(.quaternary, in: Circle())
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(title)
        .help(title)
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
        if showsSettings { setHeight(max(main, 378), of: window) }
        turn = CardTurn(mainHeight: main, settingsHeight: window.frame.height)
        // The shadow belongs to the window and can't turn with the card.
        window.hasShadow = false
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

    private var main: some View {
        ZStack(alignment: .topLeading) {
            if batch.phase == .idle {
                dropZone
                    .onGeometryChange(for: CGSize.self) { $0.size } action: { dropSize = $0 }
                    .opacity(dropOpacity)
                    .onAppear {
                        if restoreChooseFocus { chooseFocused = true }
                        restoreChooseFocus = false
                    }
            }
            if batch.phase != .idle || departure != nil {
                VStack(spacing: 12) {
                    batchStatus
                    resultList
                    Divider()
                    HStack { footer }
                }
                .opacity(departure == nil ? 1 : departureOpacity)
                .allowsHitTesting(departure == nil)
                .accessibilityHidden(departure != nil)
                .disabled(departure != nil)
            }
        }
        .overlayPreferenceValue(ResultLocations.self) { locations in
            GeometryReader { geometry in
                if let receipt {
                    FlyingPDF(motion: receipt, destination: Self.statusOrigin, size: PDFPreviewImage.statusSize) { _ in
                        if self.receipt?.id == receipt.id { self.receipt = nil }
                    }
                }
                ForEach(Array(landings.keys), id: \.self) { url in
                    if let landing = landings[url] {
                        FlyingPDF(
                            motion: landing.motion,
                            destination: visibleDestination(for: url, in: locations, geometry: geometry),
                            size: PDFPreviewImage.resultSize,
                            preview: landing.preview,
                            hasLanded: landing.hasLanded
                        ) { image in
                            guard let current = landings[url], current.motion.id == landing.motion.id,
                                  !current.hasLanded else { return }
                            landings[url]?.landedImage = image
                            landings[url]?.hasLanded = true
                        }
                        .task(id: landing.hasLanded) {
                            guard landing.hasLanded else { return }
                            // The landed tile shows the same image as the traveler for its first frame.
                            do { try await Task.sleep(for: .milliseconds(40)) } catch { return }
                            if landings[url]?.motion.id == landing.motion.id { landings[url] = nil }
                        }
                    }
                }
            }
            .clipped()
            .allowsHitTesting(false)
            .accessibilityHidden(true)
        }
        .task(id: departure?.id) { fadeClearedResults() }
        .padding()
    }

    private static let statusOrigin = CGPoint(x: PDFPreviewImage.statusSize / 2, y: PDFPreviewImage.statusSize / 2)

    private func beginReceipt() {
        finishFileMotion()
        followsResults = true
        guard !reduceMotion, !showsSettings, dropSize != .zero else { return }
        let origin = dropPoint ?? CGPoint(x: dropSize.width / 2, y: dropSize.height / 2)
        receipt = FileMotion(origin: origin, duration: 0.620)
    }

    private func resultsChanged(_ results: [Batch.SavedPDF]) {
        if results.isEmpty {
            let clearedResults = batch.results
            if !clearedResults.isEmpty { restoreChooseFocus = clearFocused }
            finishFileMotion()
            if !clearedResults.isEmpty, batch.phase == .finished, !reduceMotion, !showsSettings {
                departureOpacity = 1
                dropOpacity = 0.12
                departure = ResultDeparture(results: clearedResults)
            }
        } else if results.count > batch.results.count, let result = results.last {
            guard !reduceMotion, !showsSettings else { return }
            // Results that save during the receipt leave the status close together, in file order.
            let stagger = 0.040 * Double(min(batch.index, 3))
            let lastStart = landings.values.map(\.motion.started).max() ?? .distantPast
            let receiptEnd = receipt?.end.addingTimeInterval(stagger) ?? .distantPast
            let started = max(.now, receiptEnd, lastStart)
            landings[result.url] = ResultLanding(
                motion: FileMotion(origin: Self.statusOrigin, started: started, duration: 0.660),
                preview: result.preview
            )
        }
    }

    private func visibleDestination(for url: URL, in locations: ResultLocations, geometry: GeometryProxy) -> CGPoint? {
        guard let icon = locations.icons[url], let viewport = locations.viewport else { return nil }
        let frame = geometry[icon]
        let center = CGPoint(x: frame.midX, y: frame.midY)
        return geometry[viewport].contains(center) ? center : nil
    }

    private func finishFileMotion() {
        receipt = nil
        landings.removeAll()
        departure = nil
        dropOpacity = 1
    }

    private func fadeClearedResults() {
        guard let departure else { return }
        withAnimation(.timingCurve(FileMotion.easing, duration: 0.270)) {
            departureOpacity = 0
        }
        withAnimation(.timingCurve(FileMotion.easing, duration: 0.400).delay(0.120)) {
            dropOpacity = 1
        } completion: {
            if self.departure?.id == departure.id { self.departure = nil }
        }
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
                .focused($chooseFocused)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(isDropTarget ? Color.accentColor.opacity(0.12) : .clear, in: RoundedRectangle(cornerRadius: 12))
        .overlay {
            RoundedRectangle(cornerRadius: 12)
                .strokeBorder(isDropTarget ? Color.accentColor : .secondary, style: StrokeStyle(lineWidth: 1.5, dash: [5, 4]))
        }
        .contentShape(Rectangle())
        .dropDestination(for: URL.self) { urls, point in
            let files = urls.filter(\.isFileURL)
            // Disabling the hidden side doesn't stop it from accepting drops.
            guard !showsSettings, batch.canStart, !files.isEmpty else { return false }
            isDropTarget = false
            dropPoint = point
            batch.start(files)
            dropPoint = nil
            return true
        } isTargeted: { isDropTarget = $0 }
    }

    private var batchStatus: some View {
        Group {
            switch batch.phase {
            case .checking, .compressing:
                progress
            case .problem(let problem):
                problemStatus(problem)
            case .idle, .finished:
                let count = (departure?.results ?? batch.results).count
                if count > 0 {
                    HStack(alignment: .top, spacing: 8) {
                        Image(systemName: "checkmark.circle")
                            .font(.title2)
                            .foregroundStyle(.secondary)
                            .frame(width: PDFPreviewImage.statusSize, height: PDFPreviewImage.statusSize)
                            .opacity(receipt == nil ? 1 : 0)
                            .accessibilityHidden(true)
                        Text(count == 1 ? "1 PDF ready" : "\(count) PDFs ready").fontWeight(.semibold)
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, minHeight: 58, alignment: .topLeading)
    }

    private var progress: some View {
        var fraction: Double?
        var pages = " "
        if case .compressing(let done, let pageCount) = batch.phase {
            fraction = Double(done) / Double(pageCount)
            pages = "\(done) / \(pageCount) pages"
        }
        let title = "\(batch.phase == .checking ? "Checking" : "Compressing") \(currentFile)"
        return HStack(alignment: .top, spacing: 8) {
            PDFPreviewImage(size: PDFPreviewImage.statusSize)
                .opacity(receipt == nil ? 1 : 0)
            VStack(alignment: .leading, spacing: 6) {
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
        ScrollViewReader { scroll in
            ScrollView {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 150), alignment: .top)], spacing: 12) {
                    ForEach(departure?.results ?? batch.results, id: \.url) { result in
                        SavedPDFTile(result: result, preview: result.preview, landing: landings[result.url])
                    }
                }
            }
            .transformAnchorPreference(key: ResultLocations.self, value: .bounds) { $0.viewport = $1 }
            .onScrollPhaseChange { _, phase, context in
                switch phase {
                case .interacting, .decelerating:
                    followsResults = false
                case .idle:
                    followsResults = context.geometry.visibleRect.maxY >= context.geometry.contentSize.height - 4
                default:
                    break
                }
            }
            .onChange(of: batch.results.last?.url) { _, url in
                if let url, followsResults { scroll.scrollTo(url) }
            }
        }
        .frame(maxHeight: .infinity)
    }

    @ViewBuilder private var footer: some View {
        switch batch.phase {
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
        case .idle, .finished:
            Button("Show in Finder") { batch.showInFinder() }
            Spacer()
            Button("Clear") { batch.clear() }
                .focused($clearFocused)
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

private struct ResultLanding {
    let motion: FileMotion
    let preview: ResultPreview
    var landedImage: CGImage?
    var hasLanded = false
}

private struct ResultDeparture: Identifiable {
    let id = UUID()
    let results: [Batch.SavedPDF]
}

private struct SavedPDFTile: View {
    let result: Batch.SavedPDF
    @ObservedObject var preview: ResultPreview
    let landing: ResultLanding?

    var body: some View {
        let url = result.url
        VStack(spacing: 4) {
            PDFPreviewImage(image: landing == nil ? preview.image : landing?.landedImage, size: PDFPreviewImage.resultSize)
                .opacity(landing?.hasLanded == false ? 0 : 1)
                .anchorPreference(key: ResultLocations.self, value: .bounds) { ResultLocations(icons: [url: $0]) }
            Text(url.lastPathComponent).lineLimit(2).truncationMode(.middle).multilineTextAlignment(.center)
            Text(result.sizes.summary).font(.callout).foregroundStyle(.secondary)
            Label("Ready", systemImage: "checkmark").font(.caption).foregroundStyle(.secondary)
        }
        .padding(6)
        .frame(maxWidth: .infinity)
        .contentShape(Rectangle())
        .help(url.lastPathComponent)
        .onDrag { NSItemProvider(object: url as NSURL) }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(url.lastPathComponent), \(result.sizes.spokenDescription), Ready")
        .accessibilityHint("Drag into another app to attach this PDF, or use Show in Finder")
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
