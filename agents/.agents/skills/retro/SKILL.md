---
name: retro
description: Use after a session or on a cadence to turn incident evidence into proposed rule or skill changes. Clusters repeats, proposes diffs with an eval and a rollback, never edits.
---

# Retro

Turn evidence into a proposal; the user decides.

## Inputs

```sh
MEM=~/.agents/skills/memory/scripts/mem
$MEM incidents --since 90d
$MEM repeats --since 90d
```

Add the review must-fixes and corrections from the sessions you are reviewing.

## Gate

Propose a change only when one of these is true:

- the same `pattern_key` appears on two or more distinct dates;
- the user gave an explicit "remember/always/never" instruction.

A single incident is data, not a rule. Never edit Tier 0 or a skill in this
skill; `writing-skills` owns the edit once the user approves a row.

## Output

Rank proposals most severe first; cap at three. For each:

| field | content |
|---|---|
| pattern | `pattern_key`, dates, count |
| artifact | the one file that owns the fix |
| diff | exact before/after |
| eval | command that proves it (`route-eval` for routing, tests for scripts) |
| rollback | one line |
| net | lines added/removed; Tier 0 must net-shrink |

The proposal stays in task state; the PR body carries behavior and evidence,
never the incident lines. End with: `Apply: none. Approve one row to hand it to
feature-workflow.`

If nothing passes the gate, say so and list the keys you saw once.
