---
name: implement-issue
description: Implement a PocketPDF GitHub issue, verify it on macOS, self-review it, and open a draft PR after approval.
argument-hint: "<GitHub issue number or URL>"
disable-model-invocation: true
---

# Implement a PocketPDF issue

## 1. Establish scope and base

Read the [tracker guide](../../../docs/agents/issue-tracker.md), the issue and its comments, any blocking issues, and the relevant PocketPDF planning and development notes linked from [AGENTS.md](../../../AGENTS.md). Confirm the issue title and acceptance criteria, then check that its prerequisites are on the default branch. Base the work on the fetched default branch and create a `codex/` branch named for the issue. If the current checkout contains other work, use an isolated worktree and follow the host worktree conventions. Preserve the user's existing changes.

## 2. Implement and verify

Work through the ticket's acceptance criteria using the app's normal entry points. For file-engine tickets that call for TDD, start with a failing test for the smallest observable behavior and run the suite as each case is added.

- Check whitespace with `git diff --check`, plus `git diff --cached --check` if there are staged changes.
- List the app schemes with `xcodebuild -list -project PocketPDF/PocketPDF.xcodeproj`. Build the app scheme for macOS with derived data in a writable temporary directory. Run the relevant tests when the build has a test target or the issue adds one.
- For UI changes, run the affected workflow on a Mac. Check the normal and resized window and the appearance, keyboard, and VoiceOver behavior relevant to the change. For file handoff, drag through the actual source and destination apps, then open the PDF in a Mail draft. Record which interactions you observed and any you could not run.
- Run [self-review](../self-review/SKILL.md) against the work's base. Resolve confirmed findings and rerun checks affected by the fixes.

## 3. Get approval before publishing

Report the change, the review findings and their disposition, and the checks actually run. Ask for approval to commit, push, open a draft PR, and post review comments. Respect approval the user already gave for those actions.

## 4. Open and follow through on the draft PR

After approval, commit and push the branch. Open a draft PR against the default branch. Include the validation performed and `Closes #<issue-number>`.

Start an independent PR review in a fresh agent context. Supply the PR and issue references, the repository instructions, and the review assignment. Have the reviewer return findings with file and line references. Post confirmed findings on the PR when authorized. Read review comments, fix confirmed issues, rerun the affected checks, push the fixes, and explain any findings left open. Leave the merge to the user.
