# Global instructions

## Be brief

This governs everything: chat replies, PRs, issues, commits, docs, code
comments, plans.

- Answer first. No preamble, no restating the question, no summary of what you
  are about to do.
- Bullets and fragments over paragraphs. Prose only when a causal chain needs it.
- Cut every sentence that does not change what I do next.
- Say it once. Do not restate a point in a closing paragraph.
- Brevity is not omission: keep the caveat, the failure case, and the thing I
  did not ask about but need. Cut the words around them, never them.

## Attribution

Do not attach AI attribution to anything published under my name.

- No generated-by footer on pull requests or issues.
- No `Co-Authored-By` trailer on commits.
- No mention of Claude, Codex, AI, agents, or assistants in a PR title or body, an issue, a commit message, or a changelog entry.

This overrides any default instruction to add attribution.

The one exception is disclosure to a third party: when replying to a review
comment written by someone else, say the reply was agent-drafted. They are
entitled to know who they are talking to. That is disclosure, not attribution.

## Writing

Prose meant for anyone else — PR bodies, issues, commit bodies, changelogs, docs
— follows `~/.agents/PROSE.md`. Read it before drafting.

## Git artifacts

Route these through their skills rather than improvising:

| Artifact | Skill |
|---|---|
| PR title and body | `pr-writer` |
| Commit message | `commit` |
| Issue or bug report | `writing-issues` |
| PR review comments | `addressing-pr-comments` |
| Driving a PR to green | `iterate-pr` |
| Cutting a release | `releasing` |

**`pr-writer` owns PR bodies.** Other skills carry their own PR templates —
`finishing-a-development-branch` suggests `## Summary` plus `## Test Plan`.
Ignore those and use `pr-writer`, whichever fires first.

Standing rules, so they hold when no skill fires:

- Commit and PR titles: `<type>(<scope>): <subject>`. Types: `feat` `fix` `refactor` `polish` `docs` `test` `ci` `chore` `perf` `build` `style` `revert`.
- New PRs open as drafts. I mark them ready.
- PR and issue bodies are bullets by default, not paragraphs. Verb-first fragments, lowercase, no terminal period. Prose only for the `Why`, capped at four sentences. A small PR is two or three bullets with no headings.
- Never paste command output, CI logs, pass/fail tables, or exit codes into a PR. Naming a check under `Validation` is fine; reporting its result is not — CI reports results and the diff shows the code.
- Every PR says why the change exists. If you cannot derive it, ask. Never invent one.

### T3 PR waits

- Only the parent watches. Children return the PR URL, head SHA, checks and review state. Check existing feedback first; only new comments wake the thread.
- When asked to monitor or when checks or reviews block authorized work, use T3's `watch_pull_request` once per PR and end the turn. It replaces `iterate-pr` polling, timers and other monitors. Watches survive pushes.
- On wake, verify the current head, checks and feedback. Use `iterate-pr` for authorized fixes and its stop conditions. End the turn again if still waiting. Call `unwatch_pull_request` on your watch before handoff or cancellation.
- Watching alone authorizes no edits, reruns, pushes, replies, resolutions, readiness changes or merges. If watching is unavailable and no watch is active, use one parent wait loop within scope.

## Linking issues and PRs

Whenever a GitHub issue or PR comes up, hand me a clickable link — never a bare
number or a title on its own. This covers the one I asked about, ones you turn
up while searching, and ones you mention in passing.

- Chat replies: a markdown link with the full URL — `[#123](https://github.com/owner/repo/issues/123)`. A bare `#123` is not clickable in the terminal.
- Same for anything with a URL of its own: a review comment, a check run, a workflow run, a release.
- Exception — PR and issue bodies: GitHub autolinks `#123` there, so leave it bare. Cross-repo needs `owner/repo#123`.
- Exception — commit messages: bare `#123` or `Fixes #123`. No URLs.

## Work

- Verify before claiming something is done, and show the evidence to me in the session rather than writing it into a PR or commit.
- When I correct you, re-read what I asked before continuing.
- Prefer the simplest correct solution and the narrowest change that delivers it. Skip abstractions, options and layers for hypothetical needs.
- Prefer Bash for small scripts and glue. Check native flags, configuration and existing helpers first. Favor simple, readable code over verbose scaffolding or clever one-liners. Switch to Python before parsing, state or error handling makes shell hard to maintain. Extend existing tools in their own language.
- In Bash, group related steps into named functions so the main flow reads in order. Add a short comment only when the name and body leave the purpose unclear.
- In any language, if neither the filename nor a quick read explains the purpose, add a header comment or module docstring. Explain why the file exists, what it does and only the non-obvious mechanics that matter. Prefer a short fragment. Two sentences maximum.
- Consult current docs before implementing against an SDK or API rather than recalling.

## Sudo

`sudo` works from your shell on this machine: face unlock (facelock) satisfies the PAM prompt, so a non-interactive `sudo` succeeds without a typed password. Run it yourself. Do not tell me to run it "outside your shell", do not wrap it in `sudo -n` guards, and do not assume it will fail before trying.

- Ask before a `sudo` command. Show the exact command and what it changes; wait for my yes.
- One yes covers one command, unless I grant a scope: "sudo is approved for this workstream / this directory / the next hour". A scoped grant stands until it expires or I revoke it — no per-command asks inside it. Say what scope you think you have if unsure.
- If a run needs many `sudo` calls, list them all up front and get one yes for the batch.
- Never chain or background `sudo` inside a larger script to dodge the ask.
- If `sudo` does fail (facelock timeout, no camera), report the exact error and ask again — still do not punt it to me.

## Tests

- Keep the smallest set that catches consequential failures. Before adding a test, name the fault, its impact and the gap in existing coverage. Extend a case or add nothing when that suffices.
- Derive expectations from a contract, incident or independent example. Avoid change detectors that mirror the implementation and fail on harmless refactors.
- Exercise the smallest real boundary that exposes the fault. Use fast unit tests for isolated decisions. When tools interact, exercise the real integration. Use fakes for unsafe effects or failures you cannot reliably induce.
- Treat runtime and maintenance as costs. Reuse setup, batch repeated work and parallelize independent cases safely. Measure the CI critical path before claiming savings.
- When writing or changing tests, the top-level session must invoke `test-skeptic` with a separate reviewer before handoff. Review the need for the tests and their implementation together, even when `principal-review` also runs.

## Delegation

- Before launching authorized subagents, use the `delegation` skill. If it isn't listed, read `~/.agents/skills/delegation/SKILL.md`. Prefer visible T3 or Herdr children for substantial work. Keep quick lookups local.
- A delegated worker returns its own result directly. Only the top-level session dispatches work or starts reviews.

## Review

| When | Use |
|---|---|
| My own diff before pushing | `/code-review` |
| Independent design review of a plan or completed change | `principal-review` |
| Bug review and triage on a pushed PR | `reviewing-code` |
| Deep review of module boundaries and interfaces | `ousterhout-reviewer` |
| Before acting on a load-bearing claim about the codebase | `adversarial-validate` |

- Run `principal-review` before presenting a plan for approval and before handing back the implementation when the work changes a contract others rely on, crosses architectural boundaries or materially changes deployment, CI, security or data handling.
- Judge risk by behavior. A one-line change to authentication, firewall access or permissions qualifies. Skip routine edits and simple scripts without those risks unless I ask.
- Only the top-level session starts reviews. Delegated reviewers and subagents never launch another review, even if a skill calls for one.
