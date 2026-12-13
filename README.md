# shellenv

zsh / oh-my-zsh, tmux (Oh my tmux!) and vim configuration.

See [docs/overview.md](docs/overview.md) for the full guide: setup options,
every bundled submodule, and the features (plugins, aliases, functions, key
bindings) it provides.

## Install

On a new system, install the latest release (packages, download, links, and an
offer to switch the login shell to zsh):

```sh
curl -fsSL https://raw.githubusercontent.com/shambles07/shellenv/main/deploy.sh | sh
```

Rerun `~/shellenv/deploy.sh` to update; `--help` lists the options. To work on
shellenv itself, use a git checkout instead:

```sh
git clone --recurse-submodules <url> ~/shellenv
~/shellenv/install.sh
```

`install.sh` only creates these links in `$HOME`; everything else is loaded
straight from the repo. Anything already at one of these paths is renamed to
`<name>.orig.<timestamp>`, never deleted.

| `$HOME`             | repo                                     |
| ------------------- | ---------------------------------------- |
| `~/.zshrc`          | `zsh/zshrc`                              |
| `~/.vimrc`          | `.vimrc`                                 |
| `~/.vim`            | `.vim`                                   |
| `~/.tmux.conf`      | `.tmux.conf` (links to `.tmux/.tmux.conf`) |
| `~/.tmux.conf.local`| `.tmux.conf.local`                       |
| `~/.inputrc`        | `.inputrc`                               |

### From a release, by hand

Every release attaches `shellenv.tar.gz` (submodules included, no `.git`) and
its `.sha256`. The newest release is always at the same URL:

```sh
curl -fsSL -o shellenv.tar.gz \
    https://github.com/shambles07/shellenv/releases/latest/download/shellenv.tar.gz
tar -xzf shellenv.tar.gz -C ~        # unpacks into ~/shellenv
~/shellenv/install.sh
```

A specific version is at `.../releases/download/<version>/shellenv.tar.gz`, and
`~/shellenv/VERSION` records which release is installed. Without `.git`,
`install.sh` skips the submodule update; update by unpacking a newer release
over the old one.

## Layout

Third-party code is pulled in as git submodules and never edited in place;
all local customizations live in tracked files outside them:

| Upstream (submodule)               | Customize in                                |
| ---------------------------------- | ------------------------------------------- |
| `.oh-my-zsh`                       | `zsh/zshrc`, `zsh-custom/` (`$ZSH_CUSTOM`)  |
| `zsh-custom/plugins/*` (3rd party) | `zsh-custom/overrides.zsh`                  |
| `.tmux` (gpakosz/.tmux)            | `.tmux.conf.local`                          |
| `.vim/bundle/*`                    | `.vimrc`                                    |

- `zsh/` – `zshrc`, `zsh_aliases`, `zsh_functions`
- `zsh-custom/overrides.zsh` – tweaks to oh-my-zsh plugins (sourced after plugins load)
- `zsh-custom/completions/` – completions, e.g. `fast-theme <Tab>` lists fast-syntax-highlighting themes
- `zsh-custom/themes/` – theme wrappers that source the upstream theme, then adjust it
- `zsh-custom/plugins/{nginx,tmux-theme}` – local plugins
- `.tmux.conf.local` – loads the upstream template from `.tmux/.tmux.conf.local`,
  then applies only the local settings, so new upstream options arrive with updates.
  tpm plugins (installed on tmux start by Oh my tmux!; `<prefix> I` / `u`):
  - [tmux-autoreload](https://github.com/b0o/tmux-autoreload) – reloads the config on save; needs `entr`
  - [tmux-gentrify](https://github.com/kristopolous/tmux-gentrify) – `<prefix> M-x` cuts a pane, `M-v` pastes it
  - [tmux-notify](https://github.com/rickstaa/tmux-notify) – `<prefix> m` notifies when a pane's command finishes
    (replaces Oh my tmux!'s `<prefix> m` mouse toggle)
- `tmux/tmux-colors` (alias `tmuxtheme`) – picks the Oh my tmux! theme colours from
  a palette with a live preview of the status bar (fzf if installed, otherwise a
  numbered menu), saves them to `tmux/theme.conf` and reloads tmux
- `.vimrc` – Vundle plugins are only registered when their directory exists

## Archive

`./archive.sh` writes `shellenv_YYYYmmdd_HHMMSS.tar.gz` (git-ignored) to the
repo root: the entire repo, including submodules, hidden files and `.git`,
under a single top-level `shellenv/` directory.

If a local `upload.sh` exists (git-ignored, not included in the archive),
`archive.sh` runs it with the new archive's path as its only argument, e.g.:

```sh
#!/bin/sh
set -eu
scp "$1" user@host:/path/
```

## Changelog and releases

Changes are tracked with [changie](https://changie.dev) and collected in
`CHANGELOG.md`.

1. With each change, add a fragment: `changie new` (pick a kind, write one line).
   Fragments go to `.changes/unreleased/`; commit them with the change.
2. To cut a release:

   ```sh
   changie batch auto      # or an explicit version, e.g. changie batch v0.2.0
   changie merge           # regenerate CHANGELOG.md
   git add .changes CHANGELOG.md && git commit -m "Release $(changie latest)"
   ```

3. Merge/push to `main`. The `Release` workflow
   (`.github/workflows/release.yml`) sees a changie version with no tag yet, builds
   the tarball with `scripts/build-release.sh`, tags the commit and publishes a
   GitHub release (notes from `.changes/<version>.md`), marked as latest. Pushes
   that don't add a new version do nothing; it can also be run by hand from the
   Actions tab.

`scripts/build-release.sh <version> [outdir]` builds the same tarball locally
(into `dist/`, git-ignored) after `git submodule update --init --recursive`.

## Updating

```sh
git submodule update --remote     # move every submodule to its latest upstream
git diff --submodule              # review
git commit -am "Update submodules"
```

On other machines: `git pull && git submodule update --init --recursive`.
