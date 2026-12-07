# Council brief: <run>, round <n>

You are a council delegate (<name> is in your task line). Read this brief
fully before starting.

## Request

<the user's request, verbatim or closely paraphrased>

## Target

- Repo: `<repo>` (absolute path)
- Base: `<base ref or commit>`
- Diff: `git -C <repo> diff <base>...<head>` (or the exact command to use)
- Intent: <what the change is meant to do>
- Out of scope: <what not to review or suggest>
- Checks run: <command → result, one per line>

## Earlier findings (round 2 and later)

<!-- Delete this section in round 1. -->

What changed since round <n-1>: <summary, commit or diff command>

| Id | Delegate | Outcome | Reason |
| -- | -------- | ------- | ------ |
| <id> | <name> | fixed / declined / deferred | <why; for declined, the reasoning> |

Confirm each outcome, or explain any remaining disagreement.

## Rules

- Read-only: write only your result file under `<repo>/council/`. Make no
  other edits, commits, pushes, or PR comments. Start no subagents or hc
  terminals.
- Write your result file even if you are stuck; say what blocked you.
- If you lack access to the diff or evidence you need, mark the review
  `incomplete` and say what is missing. Do not infer the diff from another
  checkout.
- Run each Git or `hc send` command on its own, with the literal absolute
  repo path (`git -C <repo> ...`). No shell variables, pipes, or chained
  commands: they may not match the approved permission rules. If a required
  command is denied, mark the review `incomplete`.
- If auto mode reports that a hook changed a tool call and provides
  replacement input, reissue that exact input once. If it fails again,
  report the failure; do not retry or work around the permission decision.

## Result format

```markdown
# <name> — round <n>

Verdict: satisfied | changes-requested | incomplete
Score: <0-10>/10

## Findings

### <name>-<k>: <title>
- Severity: blocker | major | minor | nit
- Location: <path:line>
- Evidence: <what you saw>
- Fix: <suggested change>

## Earlier findings
<id>: confirmed | disputed — <reason>
```

Keep finding ids stable across rounds: reuse an id when you raise the same
issue again, and number new findings after your last id.
