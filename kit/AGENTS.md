## FCK USAGE LIMITS
- HANDOFF.md is the handoff. After every finished step, rewrite GOAL, DONE, NOW, NEXT, FILES, CHECK and LAST in place, one line per key, under 40 lines. Never touch the LOCAL line unless I ask.
- DONE: each finished step with its proof, the command you ran and what it printed. LAST: which agent and model wrote the handoff, and the local time.
- Tag every NEXT step [cloud] or [local]. [local] is for bulk edits, tests, docs, scripts and small fixes. [cloud] is for architecture, hard bugs and the final review.
- When you see a usage warning (85% or more of a session or weekly limit), finish the edit you are in, update HANDOFF.md and start nothing big.
- "pick it up": read HANDOFF.md, then run git status and git diff (no git? compare file times). If the files are ahead of the handoff, finish that half done step first. Tell me in 3 lines where you pick up, then do NOW and the NEXT steps in order.
- "pick it up local": the same, but a cloud agent works next to you. Do only the [local] steps, never edit a file the NOW step is working on, update HANDOFF.md after each one and stop when none are left.
- Keep the last agent's style and never undo its work without asking. Never commit, push or delete unless I ask.
