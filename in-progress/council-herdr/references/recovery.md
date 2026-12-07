# Council recovery

Read this when `launch.sh` exits 1, a launched screen does not show its
task, or when `hc wait` returns
anything other than a delegate report or `done` with a result file.

## Launch results

- `not-sent` (exit 1): the task was not delivered. Run
  `hc read council-<tag>-<name>`, resolve readiness (a trust dialog may need
  `hc keys council-<tag>-<name> down enter`, but only for a directory the
  user already trusts), then `hc send` the task line `launch.sh` would have
  used. Read before resending: a failed send may still have arrived.
- `started` but the screen shows no task: direct launches carry no
  `first_message`. Resend the task line only if the task is absent and the
  agent is idle.
- `failed` (exit 1): `hc run` itself errored. A name already in use means
  an earlier terminal is still registered: confirm it belongs to this run,
  then `hc kill` and `hc rm` it and relaunch only that delegate.
- A model or authentication error on screen means the member is
  unavailable. Report it; do not substitute another model.

## Wait results

- `blocked`: read the screen. Resolve routine readiness issues yourself.
  If a permission decision is required, ask the user. Never `--force` past it.
- `error` or exited: read why. No reply is not approval.
- `done` without a result file: incomplete. Inspect the terminal, ask the
  delegate to write its file, or report the failure.

## Restart a delegate that is gone

Keep the same `<run>` and `<tag>`. If its name is still registered, run
`hc kill council-<tag>-<name>; hc rm council-<tag>-<name>`. Then relaunch
only that delegate for the current round. For a user-named member, repeat
its manual launch (SKILL.md step 4) with the current round's task line. For
a default member:

```sh
<skill>/scripts/launch.sh --run <run> --repo <repo> --workspace <workspace> \
  <routing> --round <n> <name>
```

## Delegate stuck on permissions

A delegate that reports a denied command has an incomplete review. Fix the
launch or permissions (for Claude: the allow rules in `launch.sh`, or the
workspace's `.claude/settings.local.json`), then request a fresh review in a
new round.
