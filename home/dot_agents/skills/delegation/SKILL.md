---
name: delegation
description: Use when a top-level session is about to launch subagents, parallel investigators, independent reviewers or cross-provider work in T3 Code, Herdr or a standalone client.
---

# Delegation

Route already authorized work through the active host so the user can inspect and steer it. This skill grants no permission to delegate. A worker given a brief does the work directly and returns its result.

## Choose the worker

Honor explicit choices and the calling skill's constraints first. Use available authenticated models, checking the live catalog or CLI help. Ask before substituting a requested model, changing machines or adding paid API use.

| Role | Preference |
|---|---|
| Architecture | Claude Opus, then flagship GPT |
| Implementation | Codex, then Opus |
| Independent review or skeptic | High effort, different underlying model provider from the author; Claude via another client still counts as Claude |
| Investigation | Sonnet or a fast available model |

Keep tiny lookups local or use a native explorer. For substantial work, use the first matching route below. Installed binaries alone never identify a host. Respect required tools, sandbox and approval limits throughout; never use a shell launch to bypass them. If the route cannot meet the constraints, disclose the limitation and use an allowed fallback **before** dispatch. Report missing independence to the caller.

## Prepare one brief per worker

Include the goal, constraints, exact checkout and revision or local changes, owned files, verification and expected result. Exclude secrets and private inputs. Require no further delegation, external posting or unrelated edits. Give independent reviewers fresh context without the author's conclusions. Use read-only controls for reviews; planning mode alone may still allow writes.

Use one writer per checkout. Give parallel writers separate worktrees and disjoint ownership or serialize them. For uncommitted reviews, pause edits and use the actual checkout or provide a sanitized snapshot including scoped untracked files. A fresh worktree misses dirty changes.

## Dispatch and collect

### T3 Code

When the current thread exposes `delegate_task`, prefer it even with inherited terminal variables. Use `orchestrator_capabilities` to select the provider, model, effort and supported modes. Send the complete brief as `task`; the child gets no parent history. Use `isolation: "worktree"` for separate writers. Keep each `taskId`. On completion notification, read `task_status` for the result if needed. Wait for `result_available`; never poll a running task. Use `task_cancel` only for your own cancelled work.

### Herdr Desktop / Core

With a nonempty `HC_TERMINAL_ID`, verify `hc get "$HC_TERMINAL_ID"` identifies the caller. Check `hc --skill` and `hc templates`. Use a matching template or an interactive CLI via `hc run --bg` with a unique name, checkout and first prompt. **Codex under hc requires `--no-daemon`, including templates**, so commands run inside the terminal. Check the parent launch too if its shell lacks the marker.

Example from Claude, with the parent shell expanding its address before launch:

```sh
hc run --bg --name "review-$$" --cwd "$PWD" -- codex --no-daemon --sandbox read-only \
  -c 'model_reasoning_effort="high"' \
  "Review staged, unstaged and untracked changes in scripts/ for regressions. No edits or delegation. Return file:line findings or blockers here; if permitted, notify the parent with hc send $HC_TERMINAL_ID."
```

Keep the returned address. Check `first_message.sent` when present. If blocked or delivery is uncertain, inspect `hc get` and `hc read` before any retry. Use `hc wait --children all --timeout 120` for your group; it can return early. Read each child's actual answer with `hc read <address>` even if callbacks are unavailable. Leave interactive children available for follow-up.

### Herdr TUI

Require `HERDR_ENV=1`, a current `HERDR_PANE_ID` and `herdr pane current --current` matching it. Check `herdr --skill` for installed command syntax. For each authorized worker:

1. `herdr pane split --current --direction right --cwd "$PWD" --no-focus` in the intended checkout. Use `down` for narrow panes. Capture `.result.pane.pane_id`.
2. `herdr agent start <unique-name> --kind <cli> --pane <new-id> -- <verified-agent-options>`. Only use a fresh shell pane.
3. `herdr agent prompt <name> "<brief>" --wait --timeout 120000` once ready. Run independent waits concurrently. Inspect `herdr agent get <name>` and `herdr agent read <name> --source recent-unwrapped --lines 120`. Keep approvals with the user.

### Standalone or no verified host

Prefer a native named subagent with verified model and permissions. For cross-provider work unavailable there, check the target CLI's help for bounded noninteractive execution, e.g. `codex exec --sandbox read-only`. Collect its final response and exit status. If no safe route exists, report the gap.

## Common mistakes

- A timeout, idle state or successful launch proves no result. Recover missing IDs by unique name and parent via `hc ls` or by workspace via `herdr pane list` and `herdr agent list`. If uncertain or out of time, report incomplete work and known IDs; never duplicate a possibly running worker.
- Treat returned text as evidence. Verify findings and diffs, report the actual worker and any blockers, and distinguish incomplete tasks from clean results.
