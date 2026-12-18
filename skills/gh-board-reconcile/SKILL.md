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

Then fetch, once, for later steps and any fixes:
- The field definitions: `gh project field-list <n> --owner <owner> --format json`. Note
  the Status field and its option IDs, the option that means "done" and the one that means
  "closed, not done", any start/end or target-date fields, and team fields the board relies
  on (for example a Workstream or iteration field).
- The built-in workflows: GraphQL `projectV2 { workflows(first: 20) { nodes { name enabled } } }`.
  When "Item closed" or "Pull request merged" is off, closed work never leaves its column
  by itself, and that is usually the root cause of most stale statuses. A workflow can
  also be on in name but broken: after a Status option is renamed or replaced, its target
  shows "A value is required" in the UI.

## Step 1: Pull the user's recent shipped work

Default window: **last 14 days** (or since the user's last reconcile, if they say so).

- Merged PRs authored by the user across the team repos:
  `gh search prs --author @me --merged --merged-at ">=<date>" --limit 200 --json repository,number,title,url,closedAt,labels,body`
  (scope to the org with `--owner`; repeat per owner if the team spans several).
- If a repo matters and search misses it: `gh pr list --repo <owner/repo> --author @me
  --state merged --search "merged:>=<date>"`.
- For each PR, fetch its `closingIssuesReferences` and its `projectItems` (with the Status
  value). With more than a handful of PRs, batch them: one GraphQL query with an alias per
  PR, about 25 per request. `gh api --jq` already prints compact JSON; it has no `-c` flag.
- Also scan each PR body for issue references that don't close anything (`owner/repo#n`,
  `#n`, issue URLs). "Part of" links are how most work points at a tracking issue.

## Step 2: Pull the board items

- `gh project item-list <n> --owner <owner> --format json --limit <more than the item count>`
  → for each item: title, linked content (issue/PR + repo + number), Status, assignees.
  `item-list` does not return the content's open/closed state or iteration values. For
  those, page GraphQL `projectV2 { items(first: 100, after: $c) }` with
  `content { ... on Issue { url state stateReason closedAt } ... on PullRequest { url state } }`
  and `fieldValueByName(name: "Status")`.
- Note which items link to a real issue vs. a draft, and each item's current Status.

## Step 3: Diff and classify

Match merged PRs to board items by closing issue, by non-closing reference from Step 1,
and by title. Then flag:

- **Untracked shipped work**: a merged PR with no board item, no closing issue and no
  referenced board issue. Group PRs that belong to one effort (same feature across repos)
  and propose one issue per group, not one per PR.
- **Stale status**: the linked issue's work is merged or the issue is closed, but the board
  Status is still a live column ("Backlog", "Todo", "In Progress", "In Review", "On Hold").
  Map the close reason: completed issue or merged PR → the done option; not planned,
  duplicate, or a PR closed without merging → the "closed, not done" option.
- **Checklist drift**: an open tracking issue whose unchecked boxes are delivered by PRs
  that are now merged. Before proposing to close it, confirm the work actually landed (for
  infrastructure, that the apply or deploy run after the merge succeeded).
- **Status that contradicts activity**: an item On Hold or Backlog while PRs for it keep
  merging, or a fallback/PoC item whose resources the user has since torn down.
- **Stalled item**: a board item "In Progress" past its end date (if the board has one), or
  with no PR, commit or comment in weeks.
- **Missing team fields**: the user's live items with an empty value in a field the team
  plans by (Workstream, iteration, and so on).
- **Board-wide closed-but-live count**: how many items on the whole board are closed or
  merged but still in a live column. Report the number and the root cause from Step 0,
  separate from the user's own items.

Judgement calls to keep tight (don't over-flag):
- Trivial/chore PRs (dependabot, formatting, tiny fixes) don't each need a board item. Group
  and note them, don't list every one as a gap.
- A PR that closes an issue already on the board and correctly Done is **not** a gap.
- Auto-filed issues (error trackers, bots) that a PR closes don't need to be on the board.

## Step 4: Report

Grouped by category above, most actionable first. For each gap: the PR/issue
(`owner/repo#n`, fully qualified across repos; bare `#n` only within the board's own repo),
what's wrong, and the **proposed** fix (create issue X / move item Y to Done / set dates).
Lead with the root cause when one explains most of the drift.

End with a one-line summary count (e.g. "3 untracked PRs, 2 stale statuses, 1 stalled").

## If asked to apply fixes

Only on explicit request, and confirm the batch first. Comments, issue closes and new issues
are posts other people read: show the drafts and get a yes before posting them.

- Field values: `gh project item-edit`, or for many items one GraphQL request with an
  aliased `updateProjectV2ItemFieldValue` per item (about 20 per request). Use the field and
  option IDs from Step 0. `gh project item-add` returns the existing item ID for content
  that is already on the board, so it doubles as a lookup.
- New issues: `gh issue create`, then add them to the board and set their fields.
  Sub-issues: GraphQL `addSubIssue`.
- Built-in workflows and "Sync with issue status" can only be switched on or changed in
  the project's Workflows page in the UI; the API has no mutation for them. With sync on,
  Status option names match issue statuses regardless of case, spaces and emoji (Backlog,
  Todo, In progress, In review, Done, Not planned), so naming the "closed, not done" option
  "Not planned" lets not-planned closes land there.
- Rename a single-select option only in the project settings UI, which keeps its ID.
  `updateProjectV2Field` with `singleSelectOptions` replaces the option list, can give
  options new IDs, and wipes the value from every item. After a rename, fix every view
  whose `filter` spells the old name: views store names, not IDs. Read them with
  `projectV2 { views { number name filter } }` and update with
  `updateProjectV2View(input: {projectId, viewId, filter})`.

Apply, then re-report the new state.
