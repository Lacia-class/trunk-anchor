#!/bin/bash
# trunk-pop-gate.sh — Claude Code Stop hook
# When the branch stack depth > 0 and this turn's output doesn't contain
# a "back to trunk" / "回到主线" marker, block once to remind Claude to
# pop back to the mainline.
#
# One-shot: after the first block, a session-scoped sentinel is written.
# Subsequent stops pass through immediately — the user is NEVER trapped.
#
# Safety: any failure → exit 0 (pass through). Read-only on TRUNK.md.
#         Independent of other Stop hooks (ralph-loop, cognitive-toolkit, etc.).
set -u
INPUT=$(cat 2>/dev/null || echo '{}')

TRUNK=""
for cand in \
  "${CLAUDE_PROJECT_DIR:-}/.claude/TRUNK.md" \
  "$PWD/.claude/TRUNK.md" \
  "${CLAUDE_PROJECT_DIR:-}/TRUNK.md"
do
  if [ -n "${cand:-}" ] && [ -f "$cand" ]; then TRUNK="$cand"; break; fi
done
[ -z "$TRUNK" ] && exit 0

depth=$(awk '
  /^## (Branch Stack|本轮临时分支栈)/ {inblk=1; next}
  /^## / {inblk=0}
  inblk && $0 !~ /^<!--/ && $0 !~ /^\(empty\)/ && $0 !~ /^\(空\)/ && $0 !~ /^[[:space:]]*$/ {c++}
  END{print c+0}
' "$TRUNK" 2>/dev/null)
depth=${depth:-0}

SID=$(printf '%s' "$INPUT" | jq -r '.session_id // "default"' 2>/dev/null || echo default)
[ -z "$SID" ] && SID=default
SENT="/tmp/.trunk-popgate-warned.$SID"

# Depth 0 → closed, clear sentinel, pass through.
if [ "$depth" -eq 0 ]; then rm -f "$SENT" 2>/dev/null; exit 0; fi

# Scan recent assistant text for a "back to trunk" marker (EN or ZH).
TP=$(printf '%s' "$INPUT" | jq -r '.transcript_path // ""' 2>/dev/null || echo "")
HAS_RETURN=no
if [ -n "$TP" ] && [ -f "$TP" ]; then
  recent=$(tail -n 200 "$TP" 2>/dev/null \
    | jq -rc 'select(.type=="assistant") | .message.content[]? | select(.type=="text") | .text' 2>/dev/null \
    | tail -n 12)
  if printf '%s' "$recent" | grep -qiE 'back to trunk|back to mainline|回到主线'; then
    HAS_RETURN=yes
  fi
fi
if [ "$HAS_RETURN" = yes ]; then rm -f "$SENT" 2>/dev/null; exit 0; fi

# Already warned this session → pass through (never trap the user).
if [ -f "$SENT" ]; then exit 0; fi

# First unclosed stop → write sentinel, block once.
touch "$SENT" 2>/dev/null
printf '{"decision":"block","reason":"Branch stack depth > 0 but this turn did not close it. Please pop back to the mainline — say: Back to trunk: <mainline>, progress <X/Y>. Then remove the branch line from .claude/TRUNK.md. If the branch is still in progress, just continue (this reminder only fires once per session).","systemMessage":"🌿 trunk pop-gate: unclosed branch — pop back to mainline (once per session)"}'
exit 0
