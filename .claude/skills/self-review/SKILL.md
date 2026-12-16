---
name: self-review
description: Review a PocketPDF change independently for bugs, repo standards, and issue acceptance criteria.
disable-model-invocation: true
---

# PocketPDF self-review

## 1. Pin the change

Resolve the base named by the caller or use the work branch's default-branch base. Record the base SHA, the commit list, and the changed files. For a review before committing, include staged and unstaged changes and list relevant untracked files explicitly so reviewers read them. For a published branch, use the diff from the pinned base to the review head. Read the ticket and its comments through the [tracker guide](../../../docs/agents/issue-tracker.md).

## 2. Run three independent reviews

Spawn Bugs, Standards, and Spec reviewers in parallel. Give each reviewer a fresh conversation context (in Codex, `fork_turns: "none"`). Pass the checkout path, base and head or working-tree scope, and the reading list for their assignment. Wait for each review. If a fresh context is unavailable, report that limitation and mark the independent review incomplete.

- **Bugs** reads the diff and relevant callers and reports concrete failure scenarios with a file and line. For PocketPDF, trace cancellation during a batch, late or repeated events, partial writes, filename collisions, and the lifetime of files handed to Finder or Mail when those paths change.
- **Standards** checks the diff against [AGENTS.md](../../../AGENTS.md) and the referenced guidance relevant to the change. For macOS UI, check native controls, keyboard access, window resizing, system appearance, and errors. Cite the exact repo rule when identifying a breach. Label concerns such as duplicated transitions or speculative abstractions as suggestions when no repo rule applies.
- **Spec** checks the issue and acceptance criteria against the behavior in the diff. Cite the requirement and file or line for missing, incorrect, or extra behavior. If there is no issue or other spec, report that this review axis was skipped.

Use a fresh verifier to check consequential Bugs findings against the code and its callers. Keep the published findings tied to the exact diff reviewed.

## 3. Report and verify fixes

Report findings under Bugs, Standards, and Spec. For each, give the scenario or rule, the location, and the smallest corrective change. Identify confirmed findings, suggest fixes, and state any review or test that could not run. During issue implementation, verify fixes against the same acceptance criteria before proposing the PR.
