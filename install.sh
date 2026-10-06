#!/usr/bin/env bash
# Install (or uninstall) the /gh-board-reconcile skill for Claude Code and Codex.
#
# Both tools understand the same SKILL.md format, so the skill directory is
# symlinked into each tool's skills directory: one source of truth, and edits
# to this repo take effect immediately without reinstalling.
#
# Codex additionally gets a thin custom prompt so /gh-board-reconcile is
# always available as a slash command there.
set -euo pipefail

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

CLAUDE_SKILLS_DIR="${CLAUDE_HOME:-$HOME/.claude}/skills"
CODEX_SKILLS_DIR="${CODEX_HOME:-$HOME/.codex}/skills"
CODEX_PROMPTS_DIR="${CODEX_HOME:-$HOME/.codex}/prompts"

remove_link() {
  local dest=$1
  if [[ -L "$dest" ]]; then
    rm -- "$dest"
    echo "Removed $dest"
  elif [[ -e "$dest" ]]; then
    echo "SKIP: $dest exists and is not a symlink, leaving it untouched." >&2
  fi
}

if [[ "${1:-}" == "--uninstall" ]]; then
  remove_link "$CLAUDE_SKILLS_DIR/gh-board-reconcile"
  remove_link "$CODEX_SKILLS_DIR/gh-board-reconcile"
  remove_link "$CODEX_PROMPTS_DIR/gh-board-reconcile.md"
  exit 0
fi

link() {
  local target=$1 dest=$2
  if [[ -e "$dest" && ! -L "$dest" ]]; then
    echo "SKIP: $dest exists and is not a symlink, remove it manually first." >&2
    return 1
  fi
  ln -sfn "$target" "$dest"
  echo "Linked $dest -> $target"
}

mkdir -p "$CLAUDE_SKILLS_DIR" "$CODEX_SKILLS_DIR" "$CODEX_PROMPTS_DIR"

link "$REPO_DIR/skills/gh-board-reconcile" "$CLAUDE_SKILLS_DIR/gh-board-reconcile"
link "$REPO_DIR/skills/gh-board-reconcile" "$CODEX_SKILLS_DIR/gh-board-reconcile"
link "$REPO_DIR/codex/prompts/gh-board-reconcile.md" "$CODEX_PROMPTS_DIR/gh-board-reconcile.md"

echo
echo "Done. Invoke with /gh-board-reconcile in Claude Code and Codex."
