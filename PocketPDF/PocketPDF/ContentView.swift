import SwiftUI
import Playgrounds

struct ContentView: View {
    private let samplePDF = Bundle.main.url(forResource: "PocketPDF-Sample", withExtension: "pdf")!

    var body: some View {
        List {
            Label(samplePDF.lastPathComponent, systemImage: "doc.richtext")
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
                .onDrag { NSItemProvider(object: samplePDF as NSURL) }
                .accessibilityHint("Drag into another app to attach this PDF")
        }
        .frame(minWidth: 320, minHeight: 160)
    }
}

#Preview {
    ContentView()
}

#Playground {
    _ = 1 + 2
}
