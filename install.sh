#!/bin/bash
# install.sh — Idempotent installer for trunk-anchor hooks.
# Copies hooks to ~/.claude/hooks/ and wires them into ~/.claude/settings.json.
# Re-running is safe: existing entries are detected and skipped.
# Requires: jq
set -euo pipefail

HOOK_DIR="$HOME/.claude/hooks"
SETTINGS="$HOME/.claude/settings.json"

command -v jq >/dev/null 2>&1 || { echo "❌ jq is required. Install it first (brew install jq / apt install jq)."; exit 1; }
[ -f "$SETTINGS" ] || { echo "❌ $SETTINGS not found. Is Claude Code installed?"; exit 1; }

mkdir -p "$HOOK_DIR"

# Copy hooks
cp hooks/trunk-anchor.sh  "$HOOK_DIR/trunk-anchor.sh"
cp hooks/trunk-pop-gate.sh "$HOOK_DIR/trunk-pop-gate.sh"
chmod +x "$HOOK_DIR/trunk-anchor.sh" "$HOOK_DIR/trunk-pop-gate.sh"
echo "✓ Hooks copied to $HOOK_DIR"

# Back up settings
cp "$SETTINGS" "$SETTINGS.pre-trunk-anchor.bak"
echo "✓ Backup: $SETTINGS.pre-trunk-anchor.bak"

# Wire into settings.json (idempotent — skips if already present)
python3 - "$SETTINGS" <<'PYEOF'
import json, sys
s = sys.argv[1]
with open(s, encoding="utf-8") as f:
    d = json.load(f)
hooks = d.setdefault("hooks", {})

def ensure(event, marker, entry):
    arr = hooks.setdefault(event, [])
    for grp in arr:
        for h in grp.get("hooks", []):
            if marker in h.get("command", ""):
                return False
    arr.append(entry)
    return True

a = ensure("UserPromptSubmit", "trunk-anchor.sh",
    {"hooks": [{"type": "command", "command": 'bash "$HOME/.claude/hooks/trunk-anchor.sh"', "timeout": 5}]})
b = ensure("Stop", "trunk-pop-gate.sh",
    {"hooks": [{"type": "command", "command": 'bash "$HOME/.claude/hooks/trunk-pop-gate.sh"', "timeout": 10}]})

with open(s, "w", encoding="utf-8") as f:
    json.dump(d, f, ensure_ascii=False, indent=2)

if a: print("✓ UserPromptSubmit → trunk-anchor.sh  ADDED")
else: print("· UserPromptSubmit → trunk-anchor.sh  (already present)")
if b: print("✓ Stop → trunk-pop-gate.sh  ADDED")
else: print("· Stop → trunk-pop-gate.sh  (already present)")
PYEOF

echo ""
echo "Done! To activate in a project, copy the template:"
echo "  cp TRUNK.template.md <your-project>/.claude/TRUNK.md"
echo "  # then edit the TRUNK: and PROGRESS: lines"
echo ""
echo "To uninstall:"
echo "  rm ~/.claude/hooks/trunk-anchor.sh ~/.claude/hooks/trunk-pop-gate.sh"
echo "  cp ~/.claude/settings.json.pre-trunk-anchor.bak ~/.claude/settings.json"
