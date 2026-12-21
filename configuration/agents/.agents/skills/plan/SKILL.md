---
name: plan
description: Agree outcomes with the user, then investigate and write a plan to achieve them.
---
Do not consider implementation tasks until the user agrees the outcomes and their success conditions. If an outcome is unclear, ask focused questions. Use [`../delegating/SKILL.md`](../delegating/SKILL.md) for investigations needed to clarify outcomes or assess feasibility.

Make outcomes the main structure of the plan. Solution choices, findings, decisions, and tasks must explain how to achieve or check them. Do not let implementation details define the outcomes.

Use [`resources/plan-template.md`](resources/plan-template.md). While outcomes are unresolved, write only outcomes, findings, and decisions. Add the solution and tasks after agreement. Use lists, not tables. Each item should be only as long as needed; one sentence can be enough. Add detail or nested lists when useful, not a fixed set of fields for every item. Omit unused sections.

Use these IDs:

- `O1` — Outcome: a result the user wants and why it matters. This defines the purpose of the work.
- `O1-A1` — Acceptance criterion for `O1`: an observable condition that shows whether the outcome was achieved.
- `F1` — Finding: a relevant fact learned during investigation. Include its source and explain which outcome it affects.
- `D1` — Decision: a choice for the user. Record the options, answer, and affected outcomes. Mark unresolved choices and whether they block planning or implementation.
- `T1` — Task: one result an implementer can own and check. Link it to the outcome and acceptance criteria it supports.

Do not renumber IDs when items move. Split large tasks into children such as `T1.1`. Keep the parent ID and its requirements covered by the children.

Make each completed step atomic: leave the project whole and consistent, with its checks passing. Group code, tests, and documentation that must change together. Combine inseparable changes or use compatible intermediate steps; do not rely on later steps to repair a broken state.

State the expected sequence, dependencies, and which steps can run in parallel. Record scope, shared-file constraints, and permissions. Leave implementation choices to the implementer. Use behavioural tests for behaviour changes and suitable checks for other work.

Plan small, frequent, atomic local commits by default, normally one per completed and verified step. Record commit boundaries. Explicit user restrictions override this default.

Before handoff, check that tasks and verification cover every agreed outcome. Link each finding to the plan or explain why no action is needed. Resolve blocking decisions and remove conflicting instructions. Save the plan under `.agents/plans/` unless directed otherwise. Start [`../implementing/SKILL.md`](../implementing/SKILL.md) only when the user asks to execute the plan.
