# PocketPdf macOS UI Prototype

- **Author** Apirak Panatkool
- **Status** Draft
- **Date** 2026-12-16

## Overview

PocketPdf helps people make smaller copies of PDF slide decks for email. The first milestone is a native macOS prototype that lets someone drag PDFs from Finder into PocketPdf and drag a sample result into a Mail draft. The prototype uses a real sample PDF for the attachment and simulates compression and progress.

## The Problem

Someone sending a slide deck needs to get from an existing PDF to an email attachment without losing track of the original or guessing which file to attach. The [product blueprint](../ai-planing/index.html) sketches this flow in a browser. The window, keyboard controls, and file handoff need to be tried on macOS, where Finder and Mail participate in the same workflow.

## Goals

- Accept one or more real PDFs dragged from Finder. Provide the standard file picker through Open (⌘O) as a keyboard-accessible entry point.
- Show progress during the simulated operation. Keep the results list as the place to pick up a PDF and omit a separate save-success message.
- Let the user drag a valid sample PDF from the results list into a Mail draft. Verify the attachment opens from the draft. Keep the original input PDFs intact.
- Use standard macOS controls and system appearance. Check the main flow with keyboard navigation and VoiceOver, and in light and dark appearances. Provide Show in Finder as another way to locate the result.

## Non-Goals

- Image-based compression, output quality tuning, and measurements of size savings belong to the engine milestone.
- Custom micro-animations and the final app icon belong to the polish milestone.

## Technical Plan

```text
Finder drop or File > Open
  -> one batch with the selected settings
  -> simulated progress for each input
  -> copy a sample PDF to the output folder
  -> show the result row once the file is present
  -> drag the file to Mail, or reveal it in Finder
```

### App and window

[MyApp.swift](../PocketPDF/PocketPDF/MyApp.swift) owns the single main window, the File > Open command, and the Settings window. [ContentView.swift](../PocketPDF/PocketPDF/ContentView.swift) presents the drop area, progress, errors, and result rows. Start at the blueprint's 440 × 380 pt window size and let it resize. Keep controls and focus indicators native so the interface follows system appearance. File > Open (⌘O) and a button in the drop area use the same file picker. Settings (⌘,) holds the quality preset and output folder. See [Designing for macOS › Best practices](../.agents/skills/apple-design/references/hig/designing-for-macos.md#best-practices) and [Settings › Best practices](../.agents/skills/apple-design/references/hig/settings.md#best-practices).

### Batch and simulation

The Finder drop and the picker send file URLs to one batch controller. It captures the destination and quality preset when a batch starts, processes one input at a time, and updates a standard progress bar and the current filename. A second batch can start after Clear. Cancel stops the remaining work. Results published before cancellation stay available. If there are no results, return to the drop area. The progress bar and Cancel stay in the same location while work runs. See [Progress indicators › Best practices](../.agents/skills/apple-design/references/hig/progress-indicators.md#best-practices).

The simulator supplies progress and a sample PDF while preserving the inputs. A separate file operation copies the sample to the destination captured for the batch. Publish a result only when its final file is available. Give test outputs distinct sample names so a tester can distinguish them from real compressed copies. Keep the completed file URLs, active progress, and errors as distinct information in the batch state. The future engine replaces the simulator and supplies its generated PDF through the same completion path.

### Output and handoff

Use the blueprint's Downloads default and user-selected destination. Give colliding output names a numeric suffix. Clear removes the batch's UI state and leaves its published files available in Finder. Each result row offers its real file URL as a copy on drag. Show in Finder reveals completed files as a keyboard-accessible alternative to dragging. The row is enough feedback when a result appears. See the [product blueprint](../ai-planing/index.html#engine) and [Drag and drop › Best practices](../.agents/skills/apple-design/references/hig/drag-and-drop.md#best-practices).

If PocketPdf cannot write to the chosen output folder, stop the batch and show one standard macOS alert titled “Couldn’t Save PDF.” Name the affected file and the destination folder in the message. The alert has one acknowledgment button, **OK**. After dismissal, any results from before the failure remain available to drag. Only files saved successfully appear in the results list. See [Alerts › Best practices](../.agents/skills/apple-design/references/hig/alerts.md#best-practices).

### Prototype acceptance

On a Mac, drop multiple PDFs from Finder, watch the results appear, and drag a result into a new Mail draft. Open the attachment and confirm it is the sample PDF. Repeat with File > Open, then locate a result using Show in Finder. Cancel after the first result and verify that the completed file still opens. Clear the batch and verify that the saved PDF still exists. Trigger a folder write failure after one result. Verify that the alert appears once, the batch stops, and the first result still opens after dismissing the alert. Exercise the same controls with keyboard navigation and VoiceOver in the native window. Check appearance and filename clipping in light and dark mode at the starting size and after resizing.

## Alternatives Considered

### Use Finder as the only place to pick up results

The user would open the destination folder and drag the output from Finder into Mail. This would remove the need for a draggable results list in PocketPdf and use familiar Finder behavior. It would also require a window switch and leave PocketPdf's direct file handoff untested. The author chose to keep draggable rows and omit the separate save confirmation.

### Show an output-folder error inline

An inline error would let people keep using completed rows without dismissing a dialog. A destination failure stops the batch, so a message inside the window could be missed if the user had switched to Mail. The author chose a single alert for an unwritable output folder. Previously saved results are available after the alert is dismissed.

### Build the compression engine before the native UI

Building the engine first would produce real output sizes and expose image quality and memory problems early. It would delay testing the native window, keyboard access, and the handoff from PocketPdf to Mail until the engine was ready to supply files. The author chose to test the UI and file handoff with a sample PDF first, then build the image-based engine and finish with motion and icon polish.
