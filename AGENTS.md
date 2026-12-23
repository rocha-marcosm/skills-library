# skills-library

Curated compilation of agent skills backed by Git submodules.

## Layout

- `sources/<name>/`: Upstream skill repositories (Git submodules in `.gitmodules`).
- `skills/<skill>/`: Exposed skills — symlinks to `../sources/<name>/skills/<path>` (plus repo-local skills like `optimize-agent-scripts`).

## Commands

- Init submodules: `git submodule update --init --recursive`
- Update all submodules to remote HEAD: `git submodule update --recursive --remote`
- Add a source: `git submodule add <repo_url> sources/<name>`
- Expose a skill: `cd skills && ln -s ../sources/<name>/skills/<path> <skill_name>`

## Verification

- After updating submodules, verify no symlink in `skills/` is broken: `find skills -maxdepth 1 -xtype l`
- Commit submodule pointer updates on the current branch and push to `origin`.
