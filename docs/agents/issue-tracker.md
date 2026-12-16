# Issue tracker

Use GitHub Issues for [apirak/PocketPDF](https://github.com/apirak/PocketPDF/issues). Use the GitHub connector or `gh` to read the full issue, comments, labels, and blockers. Write issue titles in English and descriptions in Thai with English names for technical terms and interface controls.

## Publishing and dependencies

- Create approved tickets in dependency order. Apply the [ready-for-agent label](triage-labels.md) to tickets with acceptance criteria.
- Use GitHub's native **Blocked by** relationship when available. With `gh api`, the endpoint is `repos/apirak/PocketPDF/issues/<child-number>/dependencies/blocked_by`. Send the blocker's numeric database ID in `issue_id`, obtained from the issue API. Verify the relationship after publishing. If native relationships are unavailable, add a **Blocked by** line with linked issue numbers in the child body.
- If splitting an existing issue, use sub-issues where available and leave the parent unchanged otherwise.
- Start a ticket when every blocker is closed and any prerequisite code is on the default branch. Put `Closes #<issue-number>` in the implementing PR.
