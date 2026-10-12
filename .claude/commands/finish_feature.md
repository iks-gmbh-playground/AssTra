---
description: Summarize the current changes, commit them all with that summary, then stop so the context can be cleared
allowed-tools: Bash(git status:*), Bash(git diff:*), Bash(git log:*), Bash(git add:*), Bash(git commit:*)
---

Finish the current feature:

1. Run `git status` and `git diff HEAD` to see all current changes (including untracked files).
2. Write a short, to-the-point summary of what changed and why, in the style of the recent commit messages (`git log -5`). One subject line, optionally followed by a few short bullet points.
3. Stage everything with `git add -A` and commit with that summary as the commit message, ending with the attribution line from the session's system reminder, if there is one. Do not push.
4. If a file looks like it should not be committed (credentials, local settings, build output), leave it out and mention it.
5. Write out the commit message.
6. Report the commit hash and the subject line. Then tell the user to run `/clear` to clear the context, because a command cannot clear it itself.

Extra instructions from the user: $ARGUMENTS
