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
| Settings is the back of the main window. The gear or ⌘, turns the whole window over in 3D. | The window should feel like one card. | Separate window from SwiftUI's `Settings` scene |
| The window grows on the Settings side so nothing scrolls, then returns to its earlier height. | | |
| The window has a close button only. It can't minimize or go full screen. | Modeled on the Keystroke Pro welcome window. | Standard three window buttons |
| The background runs unbroken to the top edge, with no title bar divider. | | |

## Decided by the owner on 17 December 2026

| Decision | Reason or detail | Replaces |
| --- | --- | --- |
| The close button is a gray circle with an x at the top left. The Settings gear is a matching circle at the top right. | Modeled on a screenshot the owner supplied. | The system's red close button |
| The header shows **Pocket PDF** in the center. | | No app name in the window |
| **Done** is at the top right of the Settings side, which has no close button. | | Button at the bottom right |

## Implementation choices

These were made while building issues #2 and #3 and weren't decided by the owner.

- **Resizing stays on.** Issue #2 asks for a resizable window, and long result lists need the space.
- **The card turns, not the window.** macOS can't rotate a window, so `ContentView` draws the surface on a clear window and turns that. The header turns with the card. The shadow can't turn, so it hides until the card stops.
- **The window takes its taller size before the turn and gives it up after.** Animating the window's height alongside the card clipped the card's corners.
- **The gear stays visible while files are processed.** The wireframe hides it there.
- **Folder access is held until Clear.** Dragging a result to another app needs access to the folder it's in.
- **The progress bar is recreated when it gets its first value.** A reused bar kept its indeterminate animation.
- **An unfinished copy is a hidden file in the output folder.** Publishing it is then a rename on the same disk, so a half-written PDF never gets a result's name. The next batch removes any that a crash or quit left behind.
- **A page can have up to 16 × 1024 × 1024 pixels.** A round 16 million would reject a 1920 × 1080 pt slide at High Quality. A larger page pauses the batch and offers Low Size.
- **The recovery button is Replace PDF… when Low Size wouldn't help.** That happens after Low Size fails, or when Custom is already at or below it.
- **Each result shows its size before and after.** This follows the blueprint.
- **Annotations and form entries aren't copied.** Core Graphics draws only the page itself. The blueprint accepts this for the first version.

## Open question

The blueprint warns people on the first screen that compressed copies lose searchable and selectable text. Links, form entries and annotations are lost too. On 16 December 2026 the owner chose to add no warning yet. Ask again before the first release.
