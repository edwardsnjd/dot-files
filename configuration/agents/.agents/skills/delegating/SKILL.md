---
name: delegating
description: Delegate a task to a Pi subagent and check its output.
---
# Delegate one task

## Write the task prompt

The subagent cannot see the parent conversation. Write a self-contained prompt that states:

- the required result;
- relevant context and paths;
- the files or components it may change;
- permission limits, including tests, network access, and commits;
- the conditions for completion;
- the expected process output.

Specify the result and limits, not exact commands or edits. Let the subagent choose how to do and check the work. Tell it not to delegate further. Tell it to report if the task is too large or blocked.

Tell the subagent to write its result to standard output. Request a brief result, relevant file paths, checks done, and any problems. Do not request detailed logs. Subagents do not inherit CLI restrictions; pass the restrictions required for the task.

## Start the subagent

Pi supplies `PI_PROVIDER` and `PI_MODEL` to its `bash` tool. Use these values directly. Put the prompt in `task.md`.

```bash
pi --print --provider "$PI_PROVIDER" --model "$PI_MODEL" < task.md
```

Set a timeout longer than the expected duration. Do not start conflicting shared-file writers. Make sure a process has stopped before retrying its task. Save the session only when the harness does not save it.

## Check the result

Read the output and inspect the produced evidence needed to judge the result. Use that evidence instead of repeating the subagent's detailed work. Save results only when needed to check or resume the task.

A zero exit code does not prove that the task is complete. Check the output against the task requirements. Do not mark the task complete if a required check was not done. If the task is blocked or too large, change the assignment or ask for help.
