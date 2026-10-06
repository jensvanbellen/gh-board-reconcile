---
name: gh-board-reconcile
description: Reconcile the user's recent merged work against the team GitHub Projects board. Find merged PRs with no tracking issue, board items whose status is stale (work merged but still "In Progress"), and gaps that should have had an issue. Use when the user says "reconcile my board", "check the sprint board", "what's missing from the board", "board gaps", or invokes /gh-board-reconcile. Reports gaps and proposes fixes; does not change the board unless asked.
user-invocable: true
metadata:
  author: jens
---

# GitHub Board Reconcile

Cross-reference what the user actually shipped against what the team GitHub Projects board
says, and surface the drift: shipped work with no issue, issues left in a stale status,
board items with no movement. **Report and propose only. Never mutate the board or create
issues unless the user explicitly asks.**

## Step 0: Board identity

Resolve the board's owner (org or user) and project number, in this order:
1. Arguments, e.g. `/gh-board-reconcile my-org 1` or a project URL
   (`https://github.com/orgs/<owner>/projects/<n>`).
2. A default board named in the user's instructions or memory.
3. Otherwise ask. To help them pick, list candidates with
   `gh project list --owner <org>`.

Confirm it resolves with `gh project view <n> --owner <owner>`. If the owner was
renamed or moved, retry under the new owner before giving up.

Then fetch the field definitions once, for Step 2 and for any fixes:
`gh project field-list <n> --owner <owner> --format json`. Note the Status field
(and its option IDs) and any start/end or target-date fields.

## Step 1: Pull the user's recent shipped work

Default window: **last 14 days** (or since the user's last reconcile, if they say so).

- Merged PRs authored by the user across the team repos:
  `gh search prs --author @me --merged --json repository,number,title,url,closedAt,labels`
  (scope to the org with `--owner`; widen the window with `merged:>=<date>`).
- If a repo matters and search misses it: `gh pr list --repo <owner/repo> --author @me
  --state merged --search "merged:>=<date>"`.

## Step 2: Pull the board items

- `gh project item-list <n> --owner <owner> --format json --limit 200`
  → for each item: title, linked content (issue/PR + repo + number), Status field, and any
  date fields.
- Note which items link to a real issue vs. a draft, and each item's current Status.

## Step 3: Diff and classify

Match merged PRs to board items by linked issue / PR reference and by title. Then flag:

- **Untracked shipped work**: a merged PR with no board item and no closing issue. The most
  common gap: work that shipped without ever being on the board.
- **Stale status**: the linked issue's work is merged (PR closed) but the board Status is
  still "In Progress" / "Todo". Should be "Done".
- **Stalled item**: a board item "In Progress" past its end date (if the board has one)
  with no recent PR/commit activity.
- **Orphan item**: a board item whose linked issue/PR is closed/merged but the item wasn't
  moved, or points at nothing.

Judgement calls to keep tight (don't over-flag):
- Trivial/chore PRs (dependabot, formatting, tiny fixes) don't each need a board item. Group
  and note them, don't list every one as a gap.
- A PR that closes an issue already on the board and correctly Done is **not** a gap.

## Step 4: Report

Grouped by category above, most actionable first. For each gap: the PR/issue
(`owner/repo#n`, fully qualified across repos; bare `#n` only within the board's own repo),
what's wrong, and the **proposed** fix (create issue X / move item Y to Done / set dates).

End with a one-line summary count (e.g. "3 untracked PRs, 2 stale statuses, 1 stalled").

## If asked to apply fixes

Only on explicit request, and confirm the batch first. Board mutations use
`gh project item-edit` / `gh project item-add` and `gh issue create`. Use the field and
option IDs from Step 0 for Status/date edits. Apply, then re-report the new state.
