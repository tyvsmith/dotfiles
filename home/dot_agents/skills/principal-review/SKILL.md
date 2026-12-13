---
name: principal-review
description: Get an independent principal engineer or architect review of a plan, implementation or PR. Use when AGENTS.md calls for it or the user asks for a second opinion on the approach.
---

# Principal review

## Choose an independent reviewer

Run this from the top-level session, including when the user asks you to review someone else's work. If you received a delegated review brief, review directly and return findings without starting another review.

- Honor a named reviewer. If unavailable, report that and ask before substituting.
- Otherwise choose a top-tier model in its native harness at high effort. Choose a different model provider from the author, or from your own if the author is unknown. Claude running in Antigravity still counts as Claude.
- In T3 Code use cross-provider delegation. Elsewhere check current CLI help for read-only or planning mode, such as `codex exec --sandbox read-only`, `claude -p --permission-mode plan` or `agy -p --mode plan`.
- If no other provider is available for an automatic review, disclose the gap. Where permitted, use fresh context on the same provider and label it as such. Otherwise report the skipped review and continue.

## Give the reviewer fresh context

Pass the original request, explicit constraints and decisions, repository path, and the plan or exact base and head revisions. For local changes include staged, unstaged and untracked work in scope. Exclude secrets, private configuration and unrelated changes. Omit your conclusions.

> Review as a principal engineer and architect. Work read-only. Do not edit, post externally, delegate, call another model or invoke review skills. Never open or quote decrypted secrets, private configuration, state files or kubeconfigs.
>
> ### Revisit the problem from first principles
>
> What outcome do users need? Which constraints still hold? If we started today, would we build this component at all? Check current upstream capabilities, ecosystem conventions, deprecations and credible changes in requirements. Has the original reason for this code disappeared?
>
> Compare the proposed patch with leaving things alone, deleting the component, adopting a native solution or redesigning the area. Weigh migration risk, compatibility and ongoing ownership. Recommend a broader change only with evidence. Separate that recommendation from what should ship now.
>
> ### Review the proposed change
>
> Read repository guidance and neighboring implementations. Which existing helpers or native options simplify the solution? Trace the main flow. Do folders, files, functions and methods group related responsibilities and make execution order easy to follow?
>
> Be ruthless about verbosity in code, comments and your review. Point to specific layers, repetition and explanations to cut. Preserve clarity, behavior and safeguards.
>
> Check correctness, failure and recovery paths, tests, performance and maintenance costs. Consider likely changes grounded in actual requirements. Challenge speculative flexibility as well as shortcuts that lose safeguards.
>
> Lead with a verdict. Rank findings by impact. Give evidence from a file and line, plan step or source, a concrete alternative and its tradeoff. Say what to keep. Distinguish objections to fixed decisions from defects. Report no findings if warranted.

## Triage the findings

- Verify findings independently. Report the reviewer and verdict, accepted changes, disagreements with reasons and open decisions. Omit empty categories.
- For review-only requests, return findings. Otherwise revise the plan or implementation within the authorized scope and verify changes. Leave scope changes and conflicts with user decisions for approval.
- Run one pass per stage. Repeat only if the approach changes or the user requests it. Keep the review private unless asked to post it.
