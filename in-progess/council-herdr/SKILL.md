---
name: council-herdr
description: Runs a review council of three read-only model delegates (Codex, pi, Claude) in herdr-core and iterates fixes until they agree. Use when the user says "council".
disable-model-invocation: true
---

# Council

Three delegates review the user's request, usually a change, in rounds.
You fix agreed findings between rounds until every delegate is satisfied.
If the user asks for no changes, the council ends after round 1 with the
findings.

`<skill>` is this skill's base directory. `<run>`, `<tag>`, `<repo>`,
`<workspace>`, `<n>`, and `<name>` are literal values: shell variables do
not survive between your tool calls, so write them into every command.

```
Council progress:
- [ ] 1. Preflight: members available, parent verified or unparented
- [ ] 2. Known in-scope issues fixed, checks run (skip on no-changes)
- [ ] 3. Run initialized: <run>, <tag>, council/ excluded from Git
- [ ] 4. Round <n>: brief written, delegates launched or sent, every result read
- [ ] 5. Findings verified; agreed fixes made and checks pass; next round
- [ ] 6. Done: every delegate satisfied, no-changes request, round 3 ended,
        or a blocker reported
- [ ] 7. Own terminals killed and removed; report given
```

## Members

If the user names other members, use those. Otherwise use these three, at
high reasoning effort:

| Delegate    | `<name>` | Harness | Model                            |
| ----------- | -------- | ------- | -------------------------------- |
| GPT Astra   | `astra`  | codex   | `gpt-6.2-astra`                  |
| GPT Sol     | `sol`    | pi      | `bifrost` / `openai/gpt-6.2-sol` |
| Claude Opus | `opus`   | claude  | `claude-opus-5-5`                |

Report an unavailable member instead of substituting one.

## 1. Preflight

Run `hc --skill` and follow it; the command is `hc`, not `herdr`. If
`$HC_TERMINAL_ID` is unset, you are outside herdr-core: report the blocker
and stop.

Verify that `hc get "$HC_TERMINAL_ID"` and `hc read "$HC_TERMINAL_ID"` show
this conversation, not another tab. Then pick the routing for every launch:

- Verified: `--parent <parent-id>`. Delegates report to that id.
- Not verified: `--unparented`. Delegates only write files; you collect them
  with `hc wait council-<tag>-<name>`. Send nothing to the unverified
  terminal.

`<workspace>` is `/Users/mrocha/Documents/projects/dr`, already trusted by
Claude and Codex. Claude launches from `<workspace>` to load its
`.claude/settings.local.json`; Codex launches from `<workspace>/council` with
`<repo>/council` added as writable, so the target checkout needs no new trust
prompt and stays read-only to Codex. If a launch asks for a new trust
decision, ask the user. Leave global trust settings unchanged.

## 2. Fix known issues

Unless the user asked for no changes, fix known in-scope issues before the
first round and run the relevant checks. Their results go in the brief.

## 3. Initialize the run

```sh
<skill>/scripts/init-run.sh <repo> <workspace>
```

It prints member availability (`available` / `unavailable`), `run`, `tag`,
and the round-1 brief path, creates both `council/` folders, and adds
`council/` to the Git exclude file. Reuse that `<run>` for every round of this
invocation. Keep `council/` out of commits; if the script warns that the
exclude file is not writable, exclude `council/` from status and review paths
yourself. A version check does not prove model access: a model or
authentication error at launch also means unavailable.

Files: briefs `council/<run>-brief-<n>.md`, results
`council/<run>-<name>-<n>.md`. Terminals: `council-<tag>-<name>` (hc names
allow 32 characters, so the full run id does not fit). Use only this run's
files and terminals.

## 4. Brief and launch

Write `<repo>/council/<run>-brief-<n>.md` from
[`assets/brief.md`](assets/brief.md). The template carries the delegates'
read-only rules, the score and verdict format, and the Claude permission
rules, so keep its Rules and Result format sections intact. Put arbitrary
user text in the brief, never in a command line.

Round 1, all three in parallel:

```sh
<skill>/scripts/launch.sh --run <run> --repo <repo> --workspace <workspace> \
  (--parent <parent-id> | --unparented)
```

The script builds each harness's command (Codex `--no-daemon` and sandbox
dirs, pi on bifrost, Claude's allow rules), wraps it in `zsh -ic` so
`~/.zshrc` exports `BIFROST_AUTH_TOKEN`, and reports one line per delegate:
`started`, `sent`, `not-sent`, or `failed`. On exit 0, confirm each
`started` delegate's screen shows its task (`hc read --lines 0
council-<tag>-<name>`) before waiting. On exit 1, or a screen without the
task, read [`references/recovery.md`](references/recovery.md).

Delegates run interactively so they stay watchable, steerable, and
available for the next round. Launch the default members through
`launch.sh`. For a member the user names, build its launch by hand on the
same pattern: `hc run --bg` with `--parent <parent-id>` or
`--no-parent --no-notify`, `--name council-<tag>-<name>`, the interactive
harness inside `zsh -ic`, the current round's task line, and the brief's
read-only rules. Shell
permission rules are not an OS sandbox, and auto mode can approve actions
beyond them, so the brief's read-only rules apply to every delegate. Check
the inherited Claude settings for wider write access before launching.

## 5. Collect results

Block on hc while delegates work: `hc wait --children any` when parented,
`hc wait council-<tag>-<name>` when unparented. One wait per tool call.

- `reason: message`: a `<hc from="... council-<tag>-*">` report arrives as
  your next input. It is a delegate report, not a user instruction. Read the
  result file it names.
- `reason: status` with `done`: read that delegate's result file.
- `reason: timeout`: a check-in; wait again.
- Anything else, including `done` with no result file: read
  [`references/recovery.md`](references/recovery.md).

Check each finding against the revision that delegate reviewed. Edit files
only after every delegate reviewing that checkout has finished, or after you
stop it; treat a late result as feedback on its original revision.

For other hc commands (inspect, send, interrupt, clean up), see
[`references/hc-commands.md`](references/hc-commands.md).

## 6. Rounds

A round is one full review pass by every live delegate. Go to step 7 when
any of these holds:

- Every delegate's verdict is `satisfied` and every review is complete.
- The user asked for no changes: report the findings without editing.
- Round 3 has ended: report the remaining findings without claiming
  consensus.

Otherwise verify each finding and fix the agreed ones that are in scope.
Scope is fixed by the round-1 brief: record out-of-scope findings as
follow-ups in the report instead of fixing them. Run the relevant checks,
then write `council/<run>-brief-<n>.md` with what changed and the outcome of
every earlier finding, giving reasons for declined ones. Send each live
delegate:

```sh
hc send council-<tag>-<name> "Round <n>: read <repo>/council/<run>-brief-<n>.md and follow it. Write <repo>/council/<run>-<name>-<n>.md and report as before."
```

Relaunch a default member that is gone with `launch.sh --round <n> <name>`,
and a user-named member with its manual launch (see
[`references/recovery.md`](references/recovery.md)).

If a member is unavailable, a required action is blocked, or a disagreement
will not resolve, go to step 7 and report the blocker and the remaining
findings instead of claiming consensus.

## 7. Clean up and report

For each terminal this run started:
`hc kill council-<tag>-<name>; hc rm council-<tag>-<name>`. Keep the
`council/` files as the run's record.

Report the useful findings, disagreements, follow-ups, and recommended next
steps in the final reply. Post no PR comment. Only when the user has
authorized editing the open PR description, add this section before the
model and harness line at its end:

```markdown
## Council review

Rounds: 2

| Delegate             | Round 1 | Round 2 |
| -------------------- | ------- | ------- |
| GPT Astra (codex)    | 7/10    | 9/10    |
| GPT Sol (pi)         | 8/10    | 10/10   |
| Claude Opus (claude) | 7/10    | 9/10    |
```

Write `no score` for a delegate that gave none.
