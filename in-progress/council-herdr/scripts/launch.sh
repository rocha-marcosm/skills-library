#!/usr/bin/env bash
# Launch council delegates in background herdr-core terminals, in parallel.
# Usage: launch.sh --run RUN --repo REPO --workspace WORKSPACE
#                  (--parent ID | --unparented) [--round N] [NAME...]
# NAME is astra, sol, or opus; default all three. The round's brief
# (REPO/council/RUN-brief-N.md) must already exist.
# Exit 0: every delegate started; confirm each screen shows its task.
# Exit 1: a launch failed or hc reported a task not sent.
set -euo pipefail

usage() {
  sed -n '3,8p' "$0" | sed 's/^# \{0,1\}//' >&2
  exit 2
}

run='' repo='' workspace='' parent='' unparented='' round=1
while (($#)); do
  case $1 in
    --run) run=$2; shift 2 ;;
    --repo) repo=${2%/}; shift 2 ;;
    --workspace) workspace=${2%/}; shift 2 ;;
    --parent) parent=$2; shift 2 ;;
    --unparented) unparented=1; shift ;;
    --round) round=$2; shift 2 ;;
    -h | --help) usage ;;
    --*) echo "error: unknown option $1" >&2; usage ;;
    *) break ;;
  esac
done
names=("$@")
((${#names[@]})) || names=(astra sol opus)

die() { echo "error: $*" >&2; exit 2; }
[[ $run =~ ^[0-9]{8}-[0-9]{6}-[0-9a-f]{4}$ ]] || die "--run must look like 20261118-102147-a3f9"
[[ $round =~ ^[1-9][0-9]*$ ]] || die "--round must be a positive integer"
for dir in "$repo" "$workspace"; do
  [[ $dir == /* && -d $dir ]] || die "not an absolute directory: '$dir'"
done
if [[ -n $parent && -n $unparented ]] || [[ -z $parent && -z $unparented ]]; then
  die "pass exactly one of --parent ID or --unparented"
fi
brief="$repo/council/$run-brief-$round.md"
[[ -f $brief ]] || die "brief not found: $brief"
[[ -d $workspace/council ]] || die "missing $workspace/council; run init-run.sh first"
for name in "${names[@]}"; do
  [[ $name =~ ^(astra|sol|opus)$ ]] || die "unknown delegate: $name"
  if [[ $name == opus && $repo =~ [[:space:]] ]]; then
    die "Claude's permission rules cannot match a repo path with whitespace: $repo"
  fi
done

tag=${run: -4}
if [[ -n $parent ]]; then routing=(--parent "$parent"); else routing=(--no-parent --no-notify); fi

task_for() {
  local name=$1
  local task="Read $brief and follow it. Review $repo using absolute paths (for git, \`git -C '$repo' ...\`). Write your result to $repo/council/$run-$name-$round.md."
  if [[ -n $parent ]]; then
    task+=" Then run: hc send $parent \"$name done: <score>, <path>\". Report the same way if stuck."
  fi
  printf '%s' "$task"
}

# Sets cwd and cmd for one delegate.
build() {
  local name=$1 task
  task=$(task_for "$name")
  case $name in
    astra)
      # --no-daemon, or Codex commands run outside hc. workspace-write is needed:
      # -s read-only blocks both the result file and hc send. Writable dirs are
      # only <workspace>/council, <repo>/council, and the hc state folder.
      cwd="$workspace/council"
      cmd=(codex --no-daemon -m gpt-6.2-astra -c model_reasoning_effort=high
        -s workspace-write --add-dir "$HOME/.local/state/herdr-core" --add-dir "$repo/council"
        -a never "$task") ;;
    sol)
      cwd="$repo"
      cmd=(pi --provider bifrost --model openai/gpt-6.2-sol --thinking high
        --exclude-tools edit --no-session "$task") ;;
    opus)
      # Claude's Edit rule also governs Write; the leading slash before the
      # absolute repo path makes "//..." an absolute permission pattern.
      # --add-dir loads no permission rules from that dir's settings: the
      # workspace's .claude/settings.local.json and these rules are the sources.
      cwd="$workspace"
      # shellcheck disable=SC2054 # commas are part of flag values
      cmd=(claude "$task" --model claude-opus-5-5 --effort high
        --name "council-$tag-opus" --permission-mode auto
        --setting-sources user,project,local --add-dir "$repo/council"
        --tools 'Read,Grep,Glob,Write,Bash' --strict-mcp-config
        --allowedTools Read Grep Glob "Edit(/$repo/council/**)"
        "Bash(git -C $repo diff *)" "Bash(git -C $repo status *)"
        "Bash(git -C $repo log *)" "Bash(git -C $repo show *)"
        "Bash(git -C $repo rev-parse *)" "Bash(git -C $repo ls-files *)"
        'Bash(hc send *)') ;;
  esac
}

tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT

for name in "${names[@]}"; do
  build "$name"
  # zsh -ic loads ~/.zshrc, where BIFROST_AUTH_TOKEN is exported.
  inner=$(printf '%q ' "${cmd[@]}")
  hc run --bg --json "${routing[@]}" --name "council-$tag-$name" --cwd "$cwd" \
    -- zsh -ic "$inner" >"$tmp/$name.out" 2>"$tmp/$name.err" &
done
wait || true

status=0
for name in "${names[@]}"; do
  term="council-$tag-$name"
  if [[ ! -s $tmp/$name.out ]]; then
    echo "failed $term: $(cat "$tmp/$name.err")"
    status=1
    continue
  fi
  sent=$(jq -r 'if .first_message == null then "missing" else (.first_message.sent | tostring) end' "$tmp/$name.out" 2>/dev/null || echo "unparsed")
  id=$(jq -r '.address // empty' "$tmp/$name.out" 2>/dev/null || true)
  case $sent in
    true) echo "sent $term ${id}" ;;
    false)
      echo "not-sent $term ${id}: $(jq -c '.first_message' "$tmp/$name.out")"
      status=1 ;;
    *)
      # Direct (non-template) launches carry no first_message; the task is
      # in the harness argv, so check the screen instead.
      echo "started $term ${id}: confirm the task with hc read --lines 0 $term" ;;
  esac
done
exit "$status"
