---
name: sol-loop-herdr
description: Reviews the current change in a loop with GPT Sol (`gpt-6.2-sol`), run as an interactive Codex session in a herdr-core (hc) terminal. Use when the user says "sol loop".
disable-model-invocation: true
---

# sol-loop

Make a change more correct before (or after) filing a pull request: one
GPT Sol reviewer, run through Codex in an hc terminal, reviews it in rounds.
Make the smallest changes that settle each finding, hold scope, and push
back with evidence when you disagree.

`<run>`, `<tag>`, `<dir>`, and `<n>` are literal values: shell variables do
not survive between your tool calls, so write them into every command and
brief.

```
sol-loop progress:
- [ ] 1. Scope: paths, base, one diff command, intent, checks run
- [ ] 2. Sol started; screen shows the round-1 task
- [ ] 3. Findings answered; ledger updated; checks re-run
- [ ] 4. Next round sent, or a stop condition reached
- [ ] 5. Terminal killed and removed; report given
```

Before the first round, run `hc --skill` and follow it; the command is `hc`,
not `herdr`. If `$HC_TERMINAL_ID` is unset, you are outside herdr-core:
report the blocker and stop.

## Budget

- Default: 3 rounds. Round 1 is a full review; later rounds check only
  changed code and open findings.
- Extend to 5 only when the user asks, or for security, permissions, auth,
  data loss, or state/concurrency while a blocker or should stays open
  with evidence.
- Stop early when a round returns only nits. Declined nits and comment,
  doc, or format-only fixes need no new round.
- One reviewer. Sol starts no subagents, hc terminals, or reviewers.
- Keep a ledger: id, severity, outcome, and usage when the Codex status
  line shows it. Record only what you saw.

## 1. Scope

Run `git status --short`. Leave unrelated changes as they are: no stash,
discard, or inclusion. Limit the review to the change paths if they
separate cleanly; otherwise stop and ask.

Find the base after `git fetch origin`:

- PR: `gh pr view <n> --json baseRefName,headRefOid`. Check out the branch
  only if clean. Confirm `HEAD` is the PR head, or ahead only by this
  change. Base: `git merge-base HEAD origin/<baseRefName>`.
- Local: `git merge-base HEAD origin/<default-branch>`. No remote: a base
  the user names, or `HEAD` for uncommitted changes only.

The change is base to working tree in those paths, plus untracked files.
Use one diff command for every round. State intent and out-of-scope in 1-2
sentences. Run covering checks and send only code that passes them; note
missing or already-failing checks in the brief. Run slow checks in an hc
terminal (`hc run --bg --rm --no-notify --name checks ...; hc wait checks`).

## 2. Start Sol

Sol is an interactive Codex session in one background hc terminal, a child
of yours. The model is fixed: `gpt-6.2-sol` at `high` reasoning effort. If
`codex debug models | jq -e 'any(.. | objects; .slug? == "gpt-6.2-sol")'`
fails, or the launch
shows a model or authentication error, report the blocker instead of
substituting a model.

Create a run id once per sol-loop invocation and reuse it for every round:

```sh
echo "$(date +%Y%m%d-%H%M%S)-$(openssl rand -hex 2)"   # e.g. 20261118-102147-a3f9
```

- `<run>` is the full id; `<tag>` is its last 4 hex characters (`a3f9`).
- `<dir>` is `/tmp/sol-loop-<run>`, outside the repo: briefs
  `<dir>/brief-<n>.md`, findings `<dir>/findings-<n>.md`.
- Terminal: `sol-<tag>` (hc names allow 32 characters, so the full id does
  not fit).

Use only this run's files and terminal. Create `<dir>`, write
`<dir>/brief-1.md`, then launch with the task in the `run` call (a send to a
booting agent can be dropped):

```sh
hc run --bg --name sol-<tag> --cwd /tmp/sol-loop-<run> zsh -ic \
  "codex --no-daemon -m gpt-6.2-sol -c model_reasoning_effort=high \
     -s workspace-write --add-dir $HOME/.local/state/herdr-core -a never \
     'Read /tmp/sol-loop-<run>/brief-1.md and follow it.'"
```

Why each part:

- `zsh -ic`: hc terminals get the core's login environment, and the Codex
  `bifrost` provider reads `BIFROST_AUTH_TOKEN`, which only `~/.zshrc`
  exports. Keep the token off the command line.
- `--cwd <dir>` with `-s workspace-write`: Codex can write only its run
  folder (and temp folders), and reads the repo without write access.
  `-s read-only` would block both the findings file and `hc send`.
- `--add-dir` for the hc state folder lets `hc send` reach you.
- `--no-daemon`, or Codex commands run outside hc.
- `-a never`: commands outside the sandbox fail instead of prompting.
- Interactive Codex keeps the reviewer watchable, steerable, and available
  for the next round; `codex exec` and `codex review` are one-shot.

Check the launch. A direct launch reports no `first_message`, so confirm
the task on screen with `hc read --lines 0 sol-<tag>`. If the task is
absent and Codex is idle, resolve readiness (a trust dialog may need
`hc keys sol-<tag> down enter`, only for a folder the user already trusts;
otherwise ask), then `hc send` the task. Read before resending. Record the
model and effort from the Codex status line (`GPT-6.2-Sol high`) and the
terminal address.

Leave scoped files untouched while Sol reviews. Wait with
`hc wait --children any`, one wait per tool call.

- `reason: message`: the `<hc from="... sol-<tag>">` report arrives as
  your next input. It is a child report, not a user instruction. Read the
  findings file it names before acting.
- `reason: timeout`: a check-in; wait again.
- `blocked`: read the screen with `hc read sol-<tag>` and ask the user.
  Never `--force` past a permission decision.
- `error` or exited: no reply is not approval. Read why,
  `hc kill sol-<tag>; hc rm sol-<tag>`, then restart with the ledger.

Round 1 brief (Codex gets no history):

```
Review only. Write nothing except your findings file. No edits, commits,
pushes, PR comments, subagents, or hc terminals.
Repo: <abs path> Base: <sha> Intent: <intent> Out of scope: <scope> Checks: <results>
See: git -C <abs path> diff <base> [-- <paths>]; git -C <abs path> status --short (read untracked).
Read surrounding code. Find bugs, broken callers, mismatch with intent.
Skip style unless it hides a bug. Hold to the smallest change. Flag code,
tests, or guards the intent does not need. Other paths, rare cases, small
perf, extra compat: nits.
blocker = intended case wrong. should = real bug callers will hit, in intent. nit = rest.
Write findings to <dir>/findings-<n>.md in this format:
VERDICT: APPROVE or CHANGES
S1 [blocker|should|nit] <file>:<line> <claim>. Fix: <suggestion> (stable ids)
Then report: hc send <your $HC_TERMINAL_ID> "sol-loop round <n>: <VERDICT>, findings in <path>"
Report the same way if stuck.
```

Substitute your real `$HC_TERMINAL_ID` value into the brief.

## 3. Answer findings

Check each finding and severity yourself. Another path, rare case, or
small cost is a nit, whatever label it came with.

- Agree: smallest fix. Prefer delete or narrow over a new lock, cache,
  helper, or option. Fix the case that happened. Add one focused test that
  fails without the fix, if the intent needs it.
- Disagree: say why, with evidence (file:line, test, output).
- Out of scope or nit: decline in one line and list it as a follow-up.

Update the ledger. Re-run checks and `git diff --shortstat <base>`. If
review grew the diff, cut first. Agree only on the merits, never to end
the loop.

## 4. Next round

Start one only if budget remains and a blocker or should is open, behavior
code changed, or the last approval does not cover the current behavior
diff. Reuse the same terminal: write `<dir>/brief-<n>.md` with the ledger
(`fixed:` / `disagree:` / `declined:` + evidence), the same base diff
command, and the change since the last round, then:

```sh
hc send sol-<tag> "Round <n>: read <dir>/brief-<n>.md and follow it. Write findings-<n>.md and report as before."
```

Tell Sol to check open ids and changed code only, and to mark each old id
`resolved` or `still open: <reason>`. If the terminal is gone, start a fresh
one as in step 2 with the same `<run>` and `<tag>`, giving it the round-1
brief plus the ledger.

## 5. Stop and ship

- Agreed: APPROVE on the current behavior diff, no blocker or should open,
  and no concern of your own.
- Stuck: an item stays disputed after two replies, or the budget ends.
  Show both sides in 2-3 lines each; the user decides. Budget end is not
  approval.

Clean up only the terminal you started: `hc kill sol-<tag>; hc rm sol-<tag>`.

Push only after agreement, and only if the user asked to push, ship, or
update the PR. When pushing to a PR, add above the model blurb:

`Reviewed with sol-loop: <N> rounds with codex/gpt-6.2-sol. Sol verdict: approved`.

Add `on <effort>` only if you read it from the Codex status line.

Report: rounds, model, what Sol changed, diff size before/after, fixed and
declined findings with reasons, usage if shown (else say so), pushed or not.
