---
name: implementing
description: Execute an authorised implementation plan through delegated work, independent review, integration, and persistent evidence tracking.
---
# Implement an authorised plan

Start only after the user explicitly authorises the named plan and scope. Planning or review is not authorisation. Escalate scope or acceptance changes, destructive actions, and blockers that alter the plan. Continue independent authorised work.

Execution approval includes local commits under the plan's commit policy. Default to small, frequent, atomic commits if the plan has no policy. Explicit user restrictions override this default. Do not infer permission to push or rewrite history.

A wholly trivial request may stay local. For a significant request, use [`../delegating/SKILL.md`](../delegating/SKILL.md) for every investigation, edit, review, diagnosis, and final check. This includes tiny subtasks. Assign work by plan ID. Ask workers to report each acceptance criterion's result and evidence paths.

The coordinator manages requirements, dependencies, ownership, status, integration, and evidence. It may read plans, ledgers, delegate output, evidence maps, process status, project guidance, and Git name, stat, status, and commit metadata. It may run content-free hygiene checks such as `git diff --check`. It must not inspect source, full diffs, or full logs. It must not invent patches or perform behavioural checks. Delegate diagnosis when evidence conflicts. Record any user-approved exception.

Create `<plan>.execution.md` as a durable, resumable ledger. For each stable ID, record owner or session, state (`pending`, `active`, `review`, `blocked`, `unverified`, or `complete`), evidence paths, accepted finding coverage, and integration reference. Reconcile resumed entries with artifacts and evidence. Do not trust stale status. Do not repeat proven complete work.

Follow the plan's sequence and parallel-work limits. Assign clear file ownership. Preserve unrelated changes. Serialise shared-file writers, Git index operations, and integration. Use separate worktrees when concurrent same-file work is necessary. Split oversized items with child IDs such as `T2.1`. Together, children must cover every parent criterion and accepted finding. Keep the parent open until child and integration evidence covers all requirements.

Each completed step must leave the project whole and consistent. Delegate checks of that state before committing the step. Commit related code, tests, and documentation together. Do not leave a broken state for later steps to repair. Commit only the changes verified for that step.

If execution changes the agreed plan, amend the plan and ledger together. Preserve stable IDs, finding coverage, scope, dependencies, acceptance criteria, verification, ownership, and user decisions. Get approval for scope or acceptance changes.

Delegate independent detailed review for significant items. Delegate behavioural tests when behaviour changes. Route failures to an implementer or diagnostic reviewer. Update the ledger from concise evidence. Do not take over delegated implementation.

Finish with delegated integrated verification. Mark missing required checks as `unverified`. Success requires every authorised item to be complete, integrated, reviewed where significant, and covered by final verification. Report the plan path, item states, changed artifacts, checks, evidence, and blocked, unverified, risky, or deviating work in at most 250 words.
