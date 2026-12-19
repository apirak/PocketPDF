# PocketPDF decisions

Where this file disagrees with the [blueprint](../ai-planing/index.html), the [design draft](../egm/design_draft.md), the [development notes](../ai-knowledge/README.md), an issue, or general macOS guidance, this file wins.

Entries under "Decided by the owner" are settled. Don't reverse one as part of a review or cleanup. Ask the owner first, then update the entry. Entries under "Implementation choices" can change for a good reason.

## Decided by the owner on 16 December 2026

| Decision | Reason or detail | Replaces |
| --- | --- | --- |
| The minimum version is macOS 26.0. | Supporting older versions isn't needed. | Ventura 13 in the original blueprint |
| The first screen holds only the drop area and the Settings gear. | The app should look as clean as possible. | Quality picker, footer and buttons on the first screen |
| **Choose PDFs…** is a text-style button inside the drop area. | Same reason. | Button in the footer |
| The quality preset is chosen only in Settings. | Same reason. The **Try Low Size** button stays: it retries the current batch and doesn't change the preset. | Second picker on the first screen |
| The Settings gear is at the top right of the window. | It matches the wireframe, despite Apple's advice against Settings buttons in toolbars. | |
| The window has a close button only. It can't minimize or go full screen. | Modeled on the Keystroke Pro welcome window. | Standard three window buttons |
| The background runs unbroken to the top edge, with no title bar divider. | | |

## Decided by the owner on 17 December 2026

| Decision | Reason or detail | Replaces |
| --- | --- | --- |
| The close button is a circle with an x at the top left. The Settings gear is a matching circle at the top right. Both are Liquid Glass buttons. | Modeled on a screenshot the owner supplied. The glass shows clearly over the card background. | The system's red close button, then gray circles |
| The header shows **Pocket PDF** in the center. | | No app name in the window |
| While results show, the header shows their number, such as **3 PDFs ready**, in place of the app's name. | | Status line above the results |
| While a file is checked or compressed, the header shows **Checking** or **Compressing**, and the status line shows only the file's name. | The full name has more room. | **Compressing** before the file's name |
| A single result sits in the middle of the result list. Two or more form a grid. | | |
| The drop area has no dashed border, and its content is centered in the window. | | Dashed border, content centered under the header |
| The card has a moving card background: a tunnel of thin lines with light that flows toward the center. | The owner asked for it. It replaces "as clean as possible" only for the background. | Plain window background |
| The card background uses the system teal and mint colors. In light mode it draws dark lines, and in dark mode it glows. | The colors match the app icon and the drop area, and follow the platform. | The blue of the web component it's ported from |
| The card background is at full strength only while the app waits for files. It dims behind progress and results. It nearly stops while files are processed, eases to a stop behind the results, and eases back to full speed after Clear. | Text and file sizes must stay easy to read. | |
| The card's surface is the window background color at 98% opacity, without Liquid Glass. | The owner tuned it in the app. Glass draws a bright line on the top and bottom edges that can't be turned off. | Opaque window background color, then clear Liquid Glass under a 95% wash |
| Settings opens in its own window, from the gear or ⌘,. It's SwiftUI's `Settings` scene. | The 3D turn of the card didn't look tidy. | Settings on the back of the main window, with a 3D turn |
| The card background leans toward the pointer. A click doesn't make it flash. | A click in this window drags it, presses a button or chooses files. | Click surge in the web component |
| The card background stops with Reduce Motion and when the main window isn't active, which includes while Settings is in front. | The app is often left open. | |

## Implementation choices

These were made while building issues #2 and #3 and weren't decided by the owner.

- **Resizing stays on.** Issue #2 asks for a resizable window, and long result lists need the space.
- **`ContentView` draws the card's surface on a clear window.** The translucent surface then lets the desktop show through.
- **The gear stays visible while files are processed.** The wireframe hides it there.
- **Folder access is held until Clear.** Dragging a result to another app needs access to the folder it's in.
- **The progress bar is recreated when it gets its first value.** A reused bar kept its indeterminate animation.
- **An unfinished copy is a hidden file in the output folder.** Publishing it is then a rename on the same disk, so a half-written PDF never gets a result's name. The next batch removes any that a crash or quit left behind.
- **A page can have up to 16 × 1024 × 1024 pixels.** A round 16 million would reject a 1920 × 1080 pt slide at High Quality. A larger page pauses the batch and offers Low Size.
- **The recovery button is Replace PDF… when Low Size wouldn't help.** That happens after Low Size fails, or when Custom is already at or below it.
- **Each result shows its size before and after.** This follows the blueprint.
- **The card background is one view, `CardBackground`, with its shader beside it.** Replacing that view changes the background. There's no protocol or in-app choice. Building the shader needs Xcode's Metal Toolchain component: `xcodebuild -downloadComponent MetalToolchain`.
- **Annotations and form entries aren't copied.** Core Graphics draws only the page itself. The blueprint accepts this for the first version.

## Open question

The blueprint warns people on the first screen that compressed copies lose searchable and selectable text. Since 20 December 2026 copies keep the text PDFKit can read as an invisible layer, so that part of the warning no longer applies, except to PDFs whose owner disallowed copying. Links, form entries and annotations are still lost. On 16 December 2026 the owner chose to add no warning yet. Ask again before the first release.
