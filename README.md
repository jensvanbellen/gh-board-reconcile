# gh-board-reconcile

A `/gh-board-reconcile` skill for Claude Code and Codex that checks what you
actually shipped against what your team's GitHub Projects board says.

Boards drift. PRs get merged without an issue, issues sit in "In Progress"
after the work landed, and items quietly pass their end date. Run
`/gh-board-reconcile` and the agent pulls your recently merged PRs, pulls the
board items, matches them up, and reports every gap with a proposed fix. It
changes nothing unless you ask.

## Install

```bash
git clone https://github.com/jensvanbellen/gh-board-reconcile.git && cd gh-board-reconcile && ./install.sh
```

This symlinks the skill into both tools:

| Tool | Location | Invoke |
|------|----------|--------|
| Claude Code | `~/.claude/skills/gh-board-reconcile` | `/gh-board-reconcile` |
| Codex | `~/.codex/skills/gh-board-reconcile` + `~/.codex/prompts/gh-board-reconcile.md` | `/gh-board-reconcile` |

Both tools read the exact same `skills/gh-board-reconcile/SKILL.md`: one source
of truth, no drift. Because they are symlinks, edits to this repo take effect
immediately. `./install.sh --uninstall` removes everything. Restart open
sessions after installing so the skill is picked up.

## Requirements

- `gh` CLI with the `read:project` scope (`gh auth refresh -s read:project`).
  Applying fixes needs `project` instead.

## Usage

| Command | What happens |
|---------|--------------|
| `/gh-board-reconcile my-org 1` | Reconciles your last 14 days of merged PRs against project 1 of `my-org` |
| `/gh-board-reconcile <project URL>` | Same, board taken from the URL |
| `/gh-board-reconcile` | Uses the default board from your agent instructions or memory, else asks |
| "reconcile my board since the 1st" | Custom window |

To skip the argument, name a default board once in your agent instructions,
e.g. in `~/.claude/CLAUDE.md`:

```
Team board for /gh-board-reconcile: https://github.com/orgs/my-org/projects/1
```

It flags these gaps:

| Gap | Meaning |
|-----|---------|
| Untracked shipped work | Merged PR with no board item, no closing issue and no referenced issue, grouped per effort |
| Stale status | Issue closed or work merged, board still in a live column |
| Checklist drift | Open tracking issue whose unchecked boxes are delivered by merged PRs |
| Status that contradicts activity | On Hold or Backlog while PRs for it keep merging |
| Stalled item | In Progress past its end date, or no recent activity |
| Missing team fields | Your live items with an empty planning field, such as Workstream |
| Board-wide closed-but-live count | Closed items still in live columns across the board, with the root cause (usually a disabled "Item closed" workflow) |

## Design decisions

- **Report, don't mutate.** Every fix is a proposal. Board edits and new issues
  happen only on explicit request, as one confirmed batch, followed by a
  re-report.
- **Don't over-flag.** Dependabot bumps, formatting, and tiny fixes are grouped
  and noted, not listed one by one as gaps.
- **No board baked in.** The board comes from the argument or your own
  instructions, so the skill works for any org or user project.
- **Symlink install, one skill file.** Same pattern as
  [agent-handoff](https://github.com/jensvanbellen/agent-handoff): both tools
  read the identical SKILL.md, and the Codex prompt is a thin pointer so the
  slash command works there too.

## Repo layout

```
skills/gh-board-reconcile/SKILL.md    # the skill, single source of truth
codex/prompts/gh-board-reconcile.md   # thin Codex slash-command pointer
install.sh                            # symlinks into ~/.claude and ~/.codex
```

## License

Licensed under the [MIT License](LICENSE).
