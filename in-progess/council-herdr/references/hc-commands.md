# hc commands for a council run

Quick reference for the commands a council run uses. `hc --skill` is the
source of truth; run `hc <command> --help` for exact arguments. Terminal
names are `council-<tag>-<name>`.

## Inspect

```sh
hc get "$HC_TERMINAL_ID"            # which terminal you are (verify parent)
hc read --lines 40 "$HC_TERMINAL_ID" # its screen: should show this conversation
hc ls --table                        # all live terminals, including other work
hc get council-<tag>-<name>          # state, status, first_message
hc read --lines 100 council-<tag>-<name>  # screen plus history
```

While a delegate is `working`, `blocked`, or `error`, `hc read` returns only
the visible screen, marked incomplete.

## Wait

```sh
hc wait --children any        # parented: next delegate's news or a message to you
hc wait --children all        # parented: until no delegate is working
hc wait council-<tag>-<name>  # unparented: that delegate stops working or exits
```

One `hc wait` per tool call. End the tool call when it returns: a
`reason: message` report arrives as your next input only after the call ends.
`reason: timeout` (default 180 seconds) is a check-in; wait again.

## Talk

```sh
hc send council-<tag>-<name> "Round <n>: ..."   # next round's task
hc send --wait council-<tag>-<name> "..."       # send and wait for its turn
hc interrupt council-<tag>-<name>               # stop its current turn only
hc keys council-<tag>-<name> down enter         # answer a dialog (see recovery.md)
```

`hc send` refuses a `blocked` terminal unless `--force`; do not use `--force`
to bypass a permission decision.

## Clean up

```sh
hc kill council-<tag>-<name>; hc rm council-<tag>-<name>
```

Clean up only terminals this run started. Never `hc server stop` or
`hc server restart`: they affect every terminal.

## Status values

`idle`, `working`, `done`, `blocked` (a person is needed), `error`. State is
`live` or `finished`. Take status from `hc get` or `hc wait`, not from
screen text.
