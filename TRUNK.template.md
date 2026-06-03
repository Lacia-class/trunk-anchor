TRUNK: <your current mainline task>
PROGRESS: <current progress on that task>

<!-- ───────────────────────────────────────────────────────────
  This is trunk-anchor's "single source of truth" for your mainline.
  The trunk-anchor hook reads TRUNK:/PROGRESS:/branch stack depth
  and injects it into every turn. The pop-gate hook blocks once if
  the branch stack is non-empty and you haven't popped back.

  Maintenance:
  · Mainline advances  → update TRUNK: and PROGRESS: lines above.
  · Open a DETOUR      → add a line under "Branch Stack"; pop = delete it + say "Back to trunk: X".
  · New finding, not mainline → add to PARKED (default action, don't interrupt).
  · "Completed" exceeds 12   → move oldest to TRUNK.archive.md.
  · Done with the mechanism  → delete this file. All hooks go silent instantly.
──────────────────────────────────────────────────────────── -->

## Branch Stack
(empty)

## Parked
<!-- Findings worth remembering but not on the current mainline. -->

## Completed
<!-- Tasks that are done. Move here when closing out, keep ≤12 entries. -->
