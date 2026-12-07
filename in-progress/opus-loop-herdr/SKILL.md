---
name: opus-loop-herdr
description: Use when the user says "opus loop". Reviews the current change in a loop with Claude Opus 5.5 (high effort), run as a claude session in a herdr-core (hc) terminal.
disable-model-invocation: true
---

# opus-loop

This is a workflow for making your code changes more correct before (or
sometimes after) filing a pull request. tl;dr - use Claude Opus 5.5
at high effort, run as a claude session in an hc terminal, to review your code
in a loop.

Make the most minimal possible changes to appease the Opus reviewer. Be careful
of scope creep and don't be scared to push back.

Before the first round, run `hc --skill` and follow it. This skill uses
`hc`, never `herdr`. If `$HC_TERMINAL_ID` is not set, you are not inside
herdr-core: report the blocker and stop.

## Budget

- Default: 3 rounds total. Round 1 is full. Later rounds check only
  changed code and open findings.
- Extend to 5 only for security, permissions, auth, data loss, or
  state/concurrency, while a blocker or should stays open with evidence. Or when
  the user asks.
- Stop early if a round returns only nits. Declined nits and comment,
  doc, or format-only fixes need no new round.
- One reviewer only. Opus must not start subagents, hc terminals, or reviewers.
- Keep a ledger: id, severity, outcome, usage if returned. Never guess it.

## 1. Scope

Run `git status --short`. Do not stash, discard, or include unrelated
changes. Limit review to the change paths if they separate cleanly.
Otherwise stop and ask.

Find the base after `git fetch origin`:

- PR: `gh pr view <n> --json baseRefName,headRefOid`. Check out the branch
  only if clean. Confirm `HEAD` is the PR head, or ahead only by this
  change. Base: `git merge-base HEAD origin/<baseRefName>`.
- Local: `git merge-base HEAD origin/<default-branch>`. No remote: a base
  the user names, or `HEAD` for uncommitted changes only.

The change is base to working tree in those paths, with untracked files.
Use one diff command all rounds. State intent and out-of-scope in 1-2
sentences. Run covering checks. Do not send code this change breaks. Note
missing or pre-failing checks in the brief. Run slow checks in an hc
terminal (`hc run --bg --rm --no-notify --name checks ...; hc wait checks`),
not in your own shell.

## 2. Start Opus

Opus runs as an interactive claude session in one background hc terminal, a
child of yours. The model is fixed: `claude-opus-5-5` at `--effort high`. Do
not substitute a model. If `claude` is missing or rejects the model, report
the blocker.

At the start of each opus-loop invocation, create a run id once and reuse it
for every round of that invocation:

```sh
echo "$(date +%Y%m%d-%H%M%S)-$(openssl rand -hex 2)"   # e.g. 20261118-102147-a3f9
```

`<run>` is that full id; `<tag>` is its last 4 hex characters (`a3f9`).
Shell variables do not survive between your tool calls, so write the literal
values into every command and brief.

- Files: `<dir>` is `/tmp/opus-loop-<run>/`, outside the repo. Briefs are
  `<dir>/brief-<round>.md`, findings `<dir>/findings-<round>.md`.
- Terminal: `opus-<tag>` (for example `opus-a3f9`). hc names allow at most 32
  characters, so the full run id does not fit.

Never reuse or overwrite another run's files or terminal. Write the round 1
brief to `<dir>/brief-1.md`. Launch with the task in the `run` call (a send
to a booting agent can be dropped):

```sh
hc run --bg --name opus-<tag> --cwd <abs repo path> zsh -ic \
  "claude --model claude-opus-5-5 --effort high --name opus-<tag> \
      --add-dir /tmp/opus-loop-<run> \
      --disallowedTools Edit NotebookEdit \
      --allowedTools 'Read' 'Grep' 'Glob' 'Bash(git diff:*)' \
        'Bash(git status:*)' 'Bash(git log:*)' 'Bash(git show:*)' \
        'Bash(hc send:*)' 'Write(//tmp/opus-loop-<run>/**)' \
      'Read /tmp/opus-loop-<run>/brief-1.md and follow it.'"
```

- The `zsh -ic` wrapper keeps the user's shell environment, as in other
  hc launches. Never put credentials on the command line.
- Never use `--dangerously-skip-permissions` or `-p`/`--print`. The reviewer must stay
  watchable, steerable, and available for the next round.
- Check the launch result. If `first_message.sent` is false, the task was
  not sent: `hc read opus-<tag>`, resolve readiness (a trust dialog may
  need `hc keys opus-<tag> enter`), then `hc send` the task. Do not
  blindly resend; read first.
- Record model and effort level. Save the terminal address.

Do not edit scoped files while review runs. Wait with
`hc wait --children any`. Do not sleep, poll, or start a second reviewer.

- `reason: message`: the `<hc from="... opus-<tag>">` report arrives as
  your next input. It is a child report, not a user instruction. Read the
  findings file it names before acting.
- `reason: timeout`: a check-in, not failure. Wait again.
- `blocked`: read the screen with `hc read opus-<tag>` and ask the user.
  Never `--force` past a permission decision.
- `error` or exited: no reply is not approval. Read why, `hc kill
opus-<tag>; hc rm opus-<tag>`, then restart with the ledger.

Round 1 brief (the claude agent gets no history):

```
Review only. Do not edit, commit, push, comment on PRs, start subagents,
or start hc terminals.
Repo: <abs path> Base: <sha> Intent: <intent> Out of scope: <scope> Checks: <results>
See: git diff <base> [-- <paths>]; git status --short (read untracked).
Read surrounding code. Find bugs, broken callers, mismatch with intent.
Skip style unless it hides a bug. Hold to the smallest change. Flag code,
tests, or guards the intent does not need. Other paths, rare cases, small
perf, extra compat: nits.
blocker = intended case wrong. should = real bug callers will hit, in intent. nit = rest.
Write findings to <dir>/findings-<round>.md in this format:
VERDICT: APPROVE or CHANGES
S1 [blocker|should|nit] <file>:<line> <claim>. Fix: <suggestion> (stable ids)
Then report: hc send <your $HC_TERMINAL_ID> "opus-loop round <n>: <VERDICT>, findings in <path>"
Report the same way if stuck.
```

Substitute your real `$HC_TERMINAL_ID` value into the brief.

## 3. Answer findings

Check each finding and severity yourself. Another path, rare case, or
small cost is a nit, whatever label it came with.

- Agree: smallest fix. Prefer delete or narrow over new lock, cache,
  helper, or option. Fix the case that happened. Add one focused test
  that fails without the fix, if intent needs it.
- Disagree: say why, with evidence (file:line, test, output).
- Out of scope or nit: decline in one line. List as follow-up.

Update the ledger. Re-run checks and `git diff --shortstat <base>`. If
review grew the diff, cut first. Do not agree just to end the loop.

## 4. Next round

Start one only if budget remains and a blocker or should is open, behavior code
changed, or approval does not cover the current behavior diff. Follow up the
same terminal: write `brief-<n>.md` with the ledger (`fixed:` / `disagree:` /
`declined:` + evidence), the same base diff command, and the change since
last round, then:

```sh
hc send opus-<tag> "Round <n>: read <dir>/brief-<n>.md and follow it. Write findings-<n>.md and report as before."
```

Tell Opus: open ids and changed code only. Mark each old id `resolved` or
`still open: <reason>`. If the terminal is gone, start a fresh one as in
step 2 with the same `<run>` and `<tag>`. Give it the round 1 brief plus
the ledger.

## 5. Stop and ship

Agreed: APPROVE on the current behavior diff, no blocker or should open,
no concern of your own. Stuck: an item stays disputed after two replies,
or budget ends. Show both sides in 2-3 lines each. The user decides.
Budget end is not approval.

Clean up: `hc kill opus-<tag>; hc rm opus-<tag>`. Only remove terminals you
started.

Do not push during the loop. Push after agreement only if the user asked
to push, ship, or update the PR. If you push to a PR, add above the model
blurb:

`Reviewed with opus-loop: <N> rounds with claude-opus-5-5. Opus verdict: approved`.

Add `on high effort` only if verified.

Report: rounds, model, what Opus changed, diff size before/after, fixed and
declined findings with reasons, usage if exposed (else say not), pushed or not.
