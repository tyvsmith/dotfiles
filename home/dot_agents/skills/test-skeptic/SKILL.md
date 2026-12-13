---
name: test-skeptic
description: Challenge the need, design and runtime cost of proposed or changed tests. Use for the separate test review required by AGENTS.md or a test suite audit.
---

# Test skeptic

The top-level session assigns one fresh, read-only reviewer separate from the author and principal reviewer. Provide the requirement or incident, test and production diffs, nearby coverage and available CI timings. Exclude secrets. As the assigned reviewer, review directly. Do not delegate, edit the checkout, post externally or read private inputs. If no separate reviewer is available, disclose the missing pass.

## Try to remove the test

- Start with no new permanent test. Which plausible fault causes meaningful harm? What observable result distinguishes it from correct behavior? Where does that expectation come from?
- Find existing coverage, including integration checks and CI gates. Would it catch the same fault for the same inputs, at the same boundary and before the harm occurs? Prefer extending it over another fixture or suite.
- Challenge change detectors. Would a behavior-preserving rewrite break the test? Would removing the guarded operation still pass? Reject assertions copied from the patch, incidental wording, mock call sequences and fixtures that only verify themselves. Keep exact output when a consumer depends on it.
- For a regression, look for a failure before the fix and a pass afterward. For contested or high-risk coverage, try a safe fault in a disposable copy or explain what is unverified. Treat changed expectations as contract changes requiring independent justification.

## Keep the cheapest convincing evidence

- Use direct cases for decision logic. Exercise real parsers, binaries, permissions and persistent state where the interaction matters. Fake only the unsafe or uncontrollable edge. Check the observable result, including forbidden side effects.
- Check setup, process starts, repeated renders, retries and flakiness. Distinguish total compute from wall time on the slowest CI path. Reuse immutable fixtures and batch work before adding workers. Check that parallel runs cannot collide on ports, paths or shared state. Bound concurrency to runner capacity.
- Measure expensive changes on comparable runners. Label estimates. Preserve the only check protecting a consequential invariant until a replacement catches the fault at the required gate.

## Return a decision

Group related cases. Recommend **omit, merge, rewrite or keep** with the failure protected, evidence, cheaper alternative and material runtime impact. Name the surviving check or retired requirement before recommending deletion. Flag missing high-value coverage. Skip quotas and style nits.

The author verifies the findings, revises within scope and reruns affected checks. For review-only requests, return findings without edits.
