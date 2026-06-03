# trunk-anchor

**Two Claude Code hooks that fix a structural collaboration bug: the AI dives into sub-tasks and never comes back.**

## The Problem: One-Way-Valve Drift

When working on complex projects, Claude (especially Opus 4.8) exhibits a consistent pattern:

1. You give it a task
2. It discovers a sub-problem → spawns a workflow / opens a branch
3. That branch discovers another sub-problem → another branch
4. **It never explicitly returns to the mainline**
5. After several context compactions, the original task is gone
6. You're forced to ask: *"wait, what were we doing?"*

I diagnosed this by extracting "conversation skeletons" from my own Claude Code sessions and running a structured analysis. The numbers across 8 sessions:

| Metric | Value |
|--------|-------|
| Times Claude explicitly returned to the mainline after a sub-task | **0 / 8 sessions** |
| Branches opened by the assistant | 30 |
| Times I was forced to re-orient ("what's left?", "did we finish?") | 33 |
| Sessions where the main task was cleanly closed | 0 / 8 |

The root cause: a single-sentence instruction in my CLAUDE.md — *"when you discover a deeper problem, proactively suggest pivoting"* — was written to compensate for older models that **under-pivot** (ignore problems and plow ahead). Opus 4.8's dynamics are reversed: it over-pivots on every micro-discovery, and the instruction has **no symmetric "return" clause**. Topologically, it's a one-way valve — branches go in, nothing comes out.

## The Fix

Two bash hooks + one markdown file per project. No dependencies beyond `jq`.

### How it works

```
You send a message
  → trunk-anchor.sh (UserPromptSubmit hook) reads .claude/TRUNK.md
  → Injects "you are here: mainline X, progress Y, branch stack depth Z" into the turn
  → Claude sees its position on the goal tree every single turn — no memory required

Claude finishes a turn with an open branch
  → trunk-pop-gate.sh (Stop hook) detects depth > 0 and no "back to trunk" in output
  → Blocks ONCE: "pop back to the mainline before continuing"
  → Writes a session sentinel — never blocks twice (never traps the user)
```

**TRUNK.md** is a persistent file per project (not per task). The `TRUNK:` line is a **cursor** — it rolls forward as tasks complete. You never delete the file for task transitions; you only delete it to fully deactivate the mechanism for that project.

### Anti-habituation

When the mainline hasn't changed and the branch stack is empty, the hook injects a single terse line instead of the full block. This prevents a 60-turn loop from numbing the model to a repeated injection.

### BLOCKER / DETOUR / PARK protocol

New findings are classified, not automatically escalated:

- **PARK** (default) — Log it in TRUNK.md's Parked section. **Do not interrupt the mainline. Do not spawn workflows or agents.**
- **BLOCKER** — The mainline literally can't proceed without solving this. Pivot immediately, pop back when done.
- **DETOUR** — Worth doing, but the mainline can continue. Depth 1: push to branch stack, do it quickly, pop back. **Depth > 1 (a detour inside a detour): stop and ask the user first.**

## Install

Requires: `jq`, Claude Code

```bash
git clone https://github.com/anthropics/trunk-anchor.git  # ← update with your actual URL
cd trunk-anchor
chmod +x install.sh
./install.sh
```

Then activate in any project:

```bash
cp TRUNK.template.md <your-project>/.claude/TRUNK.md
# Edit the TRUNK: and PROGRESS: lines to reflect your current task
```

**That's it.** Next time you open Claude Code in that project, every turn will show the mainline anchor. Projects without a TRUNK.md are completely unaffected.

### Recommended: add to .gitignore

TRUNK.md is personal working state — it shouldn't be committed:

```
.claude/TRUNK.md
.claude/TRUNK.archive.md
```

## Uninstall

```bash
chmod +x uninstall.sh
./uninstall.sh
# Optionally delete .claude/TRUNK.md from your projects
```

Or manually:
```bash
rm ~/.claude/hooks/trunk-anchor.sh ~/.claude/hooks/trunk-pop-gate.sh
cp ~/.claude/settings.json.pre-trunk-anchor.bak ~/.claude/settings.json
```

## File Structure

```
trunk-anchor/
├── README.md                # You're reading it
├── LICENSE                  # MIT
├── hooks/
│   ├── trunk-anchor.sh      # UserPromptSubmit — injects mainline coordinates
│   └── trunk-pop-gate.sh    # Stop — blocks once if branch stack unclosed
├── TRUNK.template.md        # Copy this into your project's .claude/
├── install.sh               # Idempotent installer (backs up settings.json)
└── uninstall.sh             # Clean removal + restore backup
```

## Caveats

- The hooks inject context and block once — they can't **force** the model to comply. In testing, the combination of per-turn injection + one-shot stop-gate is sufficient, but "does the model actually pop back every time" is a behavioral property that can only be verified through real usage over time.
- If you use a Ralph Loop with a `/goal` that commands "spawn many subagents every iteration", that command-level instruction will structurally overpower this mechanism. Deactivate or rewrite such loops before expecting trunk-anchor to work.
- The pop-gate detects "back to trunk" / "back to mainline" / "回到主线" in assistant output. If Claude uses a different phrasing, the gate won't fire (but the per-turn anchor still shows the mainline).

## Origin

Built out of real frustration: after a week of working with Opus 4.8 on a complex AI engine project, I realized I had no idea what my main task was anymore. I ran a self-diagnosis workflow across 8 sessions, found the pattern was structural (not just recent), named it "One-Way-Valve Drift", and built these hooks to fix it. The design went through adversarial review — the initial version had a broken transcript detector that was caught by independent testing, not by the design agent's self-reported "all tests pass" claim.
