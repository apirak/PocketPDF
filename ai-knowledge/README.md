# PocketPdf development knowledge

Start with the [product blueprint](../ai-planing/index.html) for agreed behavior and the interactive wireframe. Keep technical notes, verified findings, and reusable implementation guidance here.

## Xcode setup

On this Mac, Xcode 27.3 and the macOS SDK are installed. The first-launch check still reports setup pending as of 16 December 2026. Open Xcode and complete any prompts it presents before creating the project. [Apple's Xcode components guide](https://developer.apple.com/documentation/xcode/downloading-and-installing-additional-xcode-components)

Create a `macOS → App` project named `PocketPdf` with SwiftUI and Swift. Use the workspace root as the save location and keep the generated project beside `ai-planing/`, `ai-knowledge/`, and `egm/`. Set the app target's minimum deployment version to macOS 26.0, as specified in the blueprint. Run the starter app on **My Mac** to verify the target before integrating PDF handling. [Apple's project setup guide](https://developer.apple.com/documentation/xcode/creating-an-xcode-project-for-an-app) · [Xcode deployment targets](https://developer.apple.com/xcode/system-requirements/)

The card background's shader needs Xcode's Metal Toolchain component, which isn't installed with Xcode. Run `xcodebuild -downloadComponent MetalToolchain` once on each Mac that builds the app.

## macOS design references

The installed Apple Design skill includes local HIG notes for [designing for macOS](../.agents/skills/apple-design/references/hig/designing-for-macos.md), [drag and drop](../.agents/skills/apple-design/references/hig/drag-and-drop.md), [progress indicators](../.agents/skills/apple-design/references/hig/progress-indicators.md), [feedback](../.agents/skills/apple-design/references/hig/feedback.md), and [alerts](../.agents/skills/apple-design/references/hig/alerts.md).

- [Apple icon guidance for PocketPDF](apple-icon-guidance.md) covers app icons, interface symbols, Icon Composer, and Xcode asset catalogs.
- [PocketPDF app icon concepts](pocketpdf-icon-concepts.md) compares six pocket-based designs and includes a concept sheet.
- [Drop area concepts](drop-zone-concepts/) shows the chosen Glass Pocket (01) and three alternatives (02–04).

## PocketPdf integration notes

- The [SwiftUI Settings example](../ai-planing/PocketPdfSettings.swift) shows the planned quality presets and destination picker. In the app, Settings is a separate window from SwiftUI's `Settings` scene. See [the decisions](../docs/decisions.md).
- For a user-selected output folder, retain a security-scoped bookmark if access must persist across launches. When using a resolved security-scoped URL, pair a successful `startAccessingSecurityScopedResource()` with `stopAccessingSecurityScopedResource()`. [Apple's App Sandbox file-access guide](https://developer.apple.com/documentation/security/accessing-files-from-the-macos-app-sandbox)
- For **Show in Finder**, pass the completed output URLs to `NSWorkspace.shared.activateFileViewerSelecting(_:)`. [AppKit reference](https://developer.apple.com/documentation/appkit/nsworkspace/activatefileviewerselecting(_:))
- The blueprint's compression flow uses Core Graphics to render one page at a time and Image I/O to encode JPEGs. PDFKit reads each page's text and Core Text draws it invisibly over the image. Open the rebuilt PDF and verify page count and file size before presenting it as a result.
