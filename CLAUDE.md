# dotfiles

Personal repository outside Centreon: the owner is `denrou`, not a Centreon organisation.

- The repository is public: never commit a secret, a token, or a colleague's name.
- Pull request flow (`personal-repos.md`). No CI, so the gate is local: `shellcheck -S warning` on a
  shell script touched (`SC2016` on a jq program is deliberate), `zsh -n .zshrc`, `plutil -lint` on
  a plist, Prettier on the Markdown touched.
- The scripts and configs go live from this checkout, through the symlinks: work in a worktree, keep
  this checkout on `main` (the weekly issue pass fast-forwards it only there), and
  `git pull --ff-only` here after the squash merge.
- After adding or removing a script in `bin/` or a file in `rex/`, or changing a plist in
  `launchd/` or the collector config in `otelcol/`, run `./install.sh` from this checkout once
  pulled: run from a worktree, it would link into the worktree.
- Never version `~/.zshenv`: it holds the secrets.
- English only, as everywhere else.
