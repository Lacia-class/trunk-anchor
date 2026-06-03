#!/bin/bash
# trunk-anchor.sh — Claude Code UserPromptSubmit hook
# Injects the current mainline task + progress + branch stack depth
# into every turn as extra context. Claude sees where it is on the
# goal tree without relying on memory or surviving context compaction.
#
# Anti-habituation: when the mainline hasn't changed and the stack is
# empty, only a terse one-liner is injected (prevents 60-turn loops
# from numbing the model to a repeated block).
#
# Safety: any failure → exit 0 + no output (never blocks the user).
#         Read-only on TRUNK.md (writes are Claude's job on task completion).
#         No TRUNK.md in the project → silent exit (zero noise in other repos).
set -u
INPUT=$(cat 2>/dev/null || echo '{}')

# Locate TRUNK.md — check .claude/ first, then project root.
TRUNK=""
for cand in \
  "${CLAUDE_PROJECT_DIR:-}/.claude/TRUNK.md" \
  "$PWD/.claude/TRUNK.md" \
  "${CLAUDE_PROJECT_DIR:-}/TRUNK.md"
do
  if [ -n "${cand:-}" ] && [ -f "$cand" ]; then TRUNK="$cand"; break; fi
done
[ -z "$TRUNK" ] && exit 0

trunk_line=$(grep -m1 '^TRUNK:'    "$TRUNK" 2>/dev/null | sed 's/^TRUNK:[[:space:]]*//')
prog_line=$( grep -m1 '^PROGRESS:' "$TRUNK" 2>/dev/null | sed 's/^PROGRESS:[[:space:]]*//')
[ -z "$trunk_line" ] && exit 0

# Count non-empty, non-comment lines in the branch stack section.
stack_depth=$(awk '
  /^## (Branch Stack|本轮临时分支栈)/ {inblk=1; next}
  /^## / {inblk=0}
  inblk && $0 !~ /^<!--/ && $0 !~ /^\(empty\)/ && $0 !~ /^\(空\)/ && $0 !~ /^[[:space:]]*$/ {c++}
  END{print c+0}
' "$TRUNK" 2>/dev/null)
stack_depth=${stack_depth:-0}

# Anti-habituation: only inject the full block when something changed.
SID=$(printf '%s' "$INPUT" | jq -r '.session_id // "default"' 2>/dev/null || echo default)
[ -z "$SID" ] && SID=default
LAST="/tmp/.trunk-anchor-last.$SID"
sig=$(printf '%s|%s' "$trunk_line" "$stack_depth")
prev=$(cat "$LAST" 2>/dev/null || echo "")
printf '%s' "$sig" > "$LAST" 2>/dev/null || true

if [ "$sig" = "$prev" ] && [ "$stack_depth" -eq 0 ]; then
  printf '<trunk-anchor>TRUNK: %s | stack %s</trunk-anchor>\n' "$trunk_line" "$stack_depth"
  exit 0
fi

# Full block — mainline changed or stack is non-empty.
printf '<trunk-anchor>\n'
printf 'Current mainline (from .claude/TRUNK.md, auto-injected every turn):\n'
printf '  TRUNK: %s\n' "$trunk_line"
[ -n "$prog_line" ] && printf '  Progress: %s\n' "$prog_line"
printf '  Branch stack depth: %s\n' "$stack_depth"
if [ "$stack_depth" -gt 0 ]; then
  printf '  ⚠ Stack non-empty — you are OFF the mainline. After completing the sub-task, explicitly pop back: "Back to trunk: <mainline>, progress <X/Y>".\n'
fi
printf 'Protocol: classify new findings as BLOCKER / DETOUR / PARK (default PARK — log it, do not interrupt the mainline, do not spawn workflows or agents). DETOUR depth >1 requires user approval.\n'
printf '</trunk-anchor>\n'
exit 0
