#!/usr/bin/env bash
# Start a council run: check member availability, create the run id, create
# council/ folders, and keep council/ out of Git status.
# Usage: init-run.sh REPO WORKSPACE   (absolute paths)
set -euo pipefail

if (($# != 2)); then
  echo "Usage: init-run.sh REPO WORKSPACE (absolute paths)" >&2
  exit 2
fi
repo=${1%/}
workspace=${2%/}
for dir in "$repo" "$workspace"; do
  if [[ $dir != /* || ! -d $dir ]]; then
    echo "error: not an absolute directory: $dir" >&2
    exit 2
  fi
done

# Availability. A version check does not prove model access; a model or
# authentication error at launch also means unavailable.
check() {
  local name=$1; shift
  if "$@" >/dev/null 2>&1; then echo "available $name"; else echo "unavailable $name ($*)"; fi
}
check astra codex --version
check sol sh -c 'pi --list-models gpt-6.2-sol | grep -q "^bifrost "'
check opus claude --version
echo "hc_terminal_id ${HC_TERMINAL_ID:-unset}"

run="$(date +%Y%m%d-%H%M%S)-$(openssl rand -hex 2)"
mkdir -p "$repo/council" "$workspace/council"

# Keep council/ out of Git status and commits for each Git checkout involved.
for dir in "$repo" "$workspace"; do
  git -C "$dir" rev-parse --is-inside-work-tree >/dev/null 2>&1 || continue
  if git -C "$dir" check-ignore -q council/; then
    echo "ignored $dir/council"
    continue
  fi
  exclude=$(cd "$dir" && git rev-parse --path-format=absolute --git-path info/exclude)
  mkdir -p "$(dirname "$exclude")" 2>/dev/null || true
  if { [[ -e $exclude && -w $exclude ]] || [[ ! -e $exclude && -w $(dirname "$exclude") ]]; } \
    && printf '%s\n' 'council/' >>"$exclude"; then
    echo "excluded $dir/council via $exclude"
  else
    echo "warning: cannot write $exclude; exclude council/ from status and review paths manually" >&2
  fi
done

echo "run $run"
echo "tag ${run: -4}"
echo "brief $repo/council/$run-brief-1.md"
