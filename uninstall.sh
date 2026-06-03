#!/bin/bash
# uninstall.sh — Remove trunk-anchor hooks and restore settings backup.
set -euo pipefail

SETTINGS="$HOME/.claude/settings.json"
BAK="$SETTINGS.pre-trunk-anchor.bak"

rm -f "$HOME/.claude/hooks/trunk-anchor.sh" "$HOME/.claude/hooks/trunk-pop-gate.sh"
echo "✓ Hooks removed"

if [ -f "$BAK" ]; then
  cp "$BAK" "$SETTINGS"
  echo "✓ settings.json restored from backup"
else
  echo "⚠ No backup found at $BAK — manually remove the hook entries from settings.json"
fi

echo ""
echo "Per-project .claude/TRUNK.md files are untouched (delete them manually if you want)."
