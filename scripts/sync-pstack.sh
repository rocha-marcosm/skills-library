#!/usr/bin/env bash
set -euo pipefail

REPO_URL="https://github.com/cursor/plugins.git"
BRANCH="main"
REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
SKILLS_DIR="$REPO_ROOT/skills"
LOCK_FILE="$SKILLS_DIR/.pstack-ref"
FOLDERS=(
  "pstack/skills/technical-writing"
  "pstack/skills/unslop"
)

TMP_DIR="$(mktemp -d)"
trap 'rm -rf "$TMP_DIR"' EXIT

echo "Fetching pstack skills from $REPO_URL ($BRANCH)..."
git clone --quiet --depth 1 --filter=blob:none --sparse --branch "$BRANCH" "$REPO_URL" "$TMP_DIR/repo"
git -C "$TMP_DIR/repo" sparse-checkout set "${FOLDERS[@]}"

UPSTREAM_SHA="$(git -C "$TMP_DIR/repo" rev-parse HEAD)"

for folder in "${FOLDERS[@]}"; do
  skill_name="$(basename "$folder")"
  src="$TMP_DIR/repo/$folder"
  dest="$SKILLS_DIR/$skill_name"

  if [[ ! -d "$src" ]]; then
    echo "Error: expected directory not found: $folder" >&2
    exit 1
  fi

  rm -rf "$dest"
  cp -a "$src" "$dest"

  # Remove "disable-model-invocation: true" from markdown files
  while IFS= read -r -d '' file; do
    sed -i '/^disable-model-invocation: true[[:space:]]*$/d' "$file"
  done < <(find "$dest" -type f -name '*.md' -print0)

  echo "Updated skills/$skill_name"
done

echo "$UPSTREAM_SHA" > "$LOCK_FILE"
echo "Recorded upstream commit: $UPSTREAM_SHA ($LOCK_FILE)"
