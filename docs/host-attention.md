# Find blocked work and missing alerts

T3 tracks threads. [Herdr Desktop](https://herdr.dev/) tracks terminals in
`herdr-core`. Herdr TUI has its own server, integrations and alerts.

First check whether the client already shows the waiting prompt. If it does,
switch away from the active tab and check notification permissions, Do Not
Disturb and the client's sound settings. If a child is missing, check the host
it was launched in below. Repair hooks only for a TUI integration problem.

## Check and repair TUI hooks

1. After an upgrade, run `herdr integration status` in the same account and
   environment as the CLI. Use `herdr integration status --outdated-only`
   to narrow the list. Check the full report for missing integrations.
2. Close the affected CLI. Back up its [integration files](https://herdr.dev/tui/docs/integrations/)
   privately, including shared settings and any existing scripts or plugins.
   Check account overrides such as `CLAUDE_CONFIG_DIR` and `CODEX_HOME`.
3. Check `chezmoi managed` for those paths first. Preserve any managed edits in
   the source before the next apply. Reinstall just that target, e.g.
   `herdr integration install claude`.
   Recheck status and start a fresh session. Repeat manually as needed.
4. To undo, close the CLI and run `herdr integration uninstall claude`
   with the same target. Restore previous files from backup, preserving
   unrelated edits. Codex uninstall leaves `config.toml` changes, including
   `[features] hooks = true`. Compare with the backup before reverting.
   Recheck status and relaunch.

| CLI | Integration target | [TUI state source](https://herdr.dev/tui/docs/agents/) |
| --- | --- | --- |
| Claude Code (`claude`) | `claude` | Screen |
| Codex (`codex`) | `codex` | Screen |
| OMP (`omp`) | `omp` | Extension required |
| OpenCode (`opencode`) | `opencode` | Plugin when reporting |
| Antigravity (`agy`) | `antigravity-cli` | Screen, session ID after first prompt |

For screen detection, hooks supply session identity. The TUI can still miss
prompts. Antigravity may show idle while children continue.

## Navigate Herdr TUI

- The [tracked config](../home/dot_config/herdr/config.toml) uses status symbols,
  system popups (`ui.toast.delivery`) and sound (`ui.sound.enabled = true`).
  Test from another workspace. The active tab suppresses popups.
- Press **Ctrl+Space**, then **o** for the notification target, **b** for the
  sidebar, **?** for help or **q** to reload config.
- Use `herdr agent list`, then `herdr agent focus TARGET` or
  `herdr agent explain TARGET`. Inspect the pane before answering.

## Follow children in Herdr Desktop

- Run CLIs directly in Desktop panes. The Agents list relies on OSC 7501
  status reports. A terminal can run without reporting status.
- Expand the default sidebar and the parent’s chevron. Live terminals started
  inside it with [`hc run`](https://herdr.dev/core/) nest below it. Click a child
  to focus or peek. **Keep** gives a pane to a child. Provider-internal
  subagents may only appear inside the provider.
- Use **Alt+Down/Up** with default bindings or `herdr-app do agent.next`.
  Find a child in `herdr-app ls` and use `herdr-app do agent.focus --terminal t7`
  with its actual ID. Check finished terminals with `hc ls --all`.
- Open **Settings → Alerts**. Test both sounds with **Play**. Muting sound
  leaves in-app notices. Click a notice to return to its terminal.
- For an optional provider tree, look up `subagent-tree` in the
  [gallery](https://herdr.dev/gallery/?type=mods). Graph coverage depends on
  the provider and available events. Review third-party code and transcript
  access before installing. Verify missing branches against the CLI.

## Set T3 alerts

- In **Settings → General → Notifications**, set **Thread notifications**
  per device. Keep T3 open and allow OS or browser notifications. Use the
  desktop app or a secure browser context for system alerts.
- [System alerts](https://github.com/pingdotgg/t3code/blob/v0.1.16/apps/web/src/components/ThreadNotificationCoordinator.tsx)
  can expose thread titles on the lock screen. Choose **Sound only** or
  **Off** for privacy. Set **In-app notifications** separately for other
  threads while T3 has focus. Check the thread’s subagents panel when available.

## Validate live

1. Try each CLI above in fresh Desktop and TUI panes, then each available
   T3 provider. Record unavailable providers and missing state separately.
2. In a scratch project, request a harmless action that needs approval.
   Switch workspace or unfocus T3. Compare working, waiting and completion
   with the visible prompt. Deny the request, then try a simple read-only task.
3. Check sound, popup count and click destination. Repeat in focus.
4. Ask a Desktop agent to run `hc run --bg -- codex --no-daemon --sandbox read-only`. Check the child in
   `herdr-app ls` and the sidebar. Compare with a provider-native child
   in the provider’s own view. Close the test sessions.
