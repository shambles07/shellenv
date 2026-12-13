# shellenv overview

A detailed guide to what shellenv sets up, what it bundles and what it
provides. The [README](../README.md) has the short version.

- [Setup](#setup)
- [How it fits together](#how-it-fits-together)
- [What's included](#whats-included)
- [Features](#features)
- [Releases and the changelog](#releases-and-the-changelog)

## Setup

### On a new system: `deploy.sh`

```sh
curl -fsSL https://raw.githubusercontent.com/shambles07/shellenv/main/deploy.sh | sh
```

`deploy.sh` installs the newest GitHub release:

1. **Packages.** Installs whichever of `zsh`, `tmux`, `vim` and `git` are missing,
   plus `entr` and `fzf` when the package manager has them (apt-get, dnf, yum or
   brew; `sudo` when not root). With apt, existing config files are kept rather
   than prompting. Optional packages that fail (e.g. `entr`/`fzf` on EL without
   EPEL) only produce a warning.
2. **Download.** Fetches `shellenv.tar.gz` from
   `releases/latest/download/` (or `releases/download/<tag>/` with `--version`)
   with curl or wget, and verifies it against the published `.sha256`.
3. **Unpack.** Into `~/shellenv` (or `--dir`). If that directory already holds
   the same version, this step is skipped. Anything else there is renamed to
   `<dir>.orig.<timestamp>`, never deleted; a git checkout is refused unless
   `--force`. A `tmux/theme.conf` saved by `tmuxtheme` is carried over.
4. **Link.** Runs `install.sh` (below).
5. **Login shell.** Offers to `chsh` to zsh (adding it to `/etc/shells` if
   needed). Without a terminal to ask on, it only prints the command, unless
   `--yes` was given.

| Option | Effect |
| --- | --- |
| `-v`, `--version <tag>` | install a specific release, e.g. `v0.1.0` (env `SHELLENV_VERSION`) |
| `-d`, `--dir <path>` | install directory, default `~/shellenv` (env `SHELLENV_DIR`) |
| `-f`, `--force` | reinstall even if up to date; replace a git checkout |
| `-y`, `--yes` | change the login shell without asking |
| `--no-packages` | don't install system packages |
| `--no-chsh` | don't touch the login shell |

Pass options through the pipe with `sh -s --`:

```sh
curl -fsSL https://raw.githubusercontent.com/shambles07/shellenv/main/deploy.sh | sh -s -- --version v0.1.0 --no-chsh
```

The script is included in every release, so an installed copy updates itself
in place with `~/shellenv/deploy.sh`.

### From a git checkout (for working on shellenv)

```sh
git clone --recurse-submodules https://github.com/shambles07/shellenv.git ~/shellenv
~/shellenv/install.sh
```

Update with `git pull && git submodule update --init --recursive`.

### `install.sh`

Links the entry points into `$HOME` and nothing else; everything else is
loaded from the shellenv directory. Existing files are renamed to
`<name>.orig.<timestamp>`. In a git checkout it first runs
`git submodule update --init --recursive`; in an unpacked release (no `.git`)
it skips that, since the submodules are already in the tarball.

| `$HOME` | shellenv |
| --- | --- |
| `~/.zshrc` | `zsh/zshrc` |
| `~/.vimrc` | `.vimrc` |
| `~/.vim` | `.vim` |
| `~/.tmux.conf` | `.tmux.conf` (→ `.tmux/.tmux.conf`) |
| `~/.tmux.conf.local` | `.tmux.conf.local` |
| `~/.inputrc` | `.inputrc` |

## How it fits together

- `zsh/zshrc` finds the shellenv directory by resolving its own `~/.zshrc`
  symlink, so shellenv works from any location; `$SHELLENV` holds the path.
- Third-party code is included as git submodules and is never edited. Local
  changes live in tracked files that load the upstream code first and then
  adjust it:

  | Upstream | Customized in |
  | --- | --- |
  | `.oh-my-zsh` | `zsh/zshrc`, `zsh-custom/` (`$ZSH_CUSTOM`) |
  | third-party zsh plugins | `zsh-custom/overrides.zsh` |
  | upstream oh-my-zsh themes | `zsh-custom/themes/*.zsh-theme` wrappers |
  | `.tmux` (Oh my tmux!) | `.tmux.conf.local` |
  | `.vim/bundle/*` | `.vimrc` |

- oh-my-zsh's self-updater is disabled; submodules are updated with
  `git submodule update --remote` and shipped in the next release.

## What's included

### Submodules

Release tarballs contain all of these, checked out at the commit recorded in
the release.

| Path | Upstream | Purpose |
| --- | --- | --- |
| `.oh-my-zsh` | [ohmyzsh/ohmyzsh](https://github.com/ohmyzsh/ohmyzsh) | zsh framework: plugins, themes, completion setup |
| `zsh-custom/plugins/zsh-autosuggestions` | [zsh-users/zsh-autosuggestions](https://github.com/zsh-users/zsh-autosuggestions) | grey inline suggestions from history; → accepts |
| `zsh-custom/plugins/fast-syntax-highlighting` | [zdharma-continuum/fast-syntax-highlighting](https://github.com/zdharma-continuum/fast-syntax-highlighting) | command-line syntax highlighting; themes via `fast-theme` |
| `zsh-custom/plugins/zsh-completions` | [zsh-users/zsh-completions](https://github.com/zsh-users/zsh-completions) | extra completion definitions (added to `fpath`) |
| `zsh-custom/plugins/zsh-completion-generator` | [RobSis/zsh-completion-generator](https://github.com/RobSis/zsh-completion-generator) | `gencomp <cmd>` builds completions from `--help` output |
| `.tmux` | [gpakosz/.tmux](https://github.com/gpakosz/.tmux) | Oh my tmux!: tmux config, status bar, tpm integration |
| `.vim/bundle/Vundle.vim` | [VundleVim/Vundle.vim](https://github.com/VundleVim/Vundle.vim) | vim plugin manager |
| `.vim/bundle/vim-fugitive` | [tpope/vim-fugitive](https://github.com/tpope/vim-fugitive) | git inside vim (`:Git`) |
| `.vim/bundle/vim-tmux-navigator` | [christoomey/vim-tmux-navigator](https://github.com/christoomey/vim-tmux-navigator) | move between vim splits and tmux panes with the same keys |
| `.vim/bundle/vim-medic_chalk` | [ParamagicDev/vim-medic_chalk](https://github.com/ParamagicDev/vim-medic_chalk) | vim colour scheme |

### Installed on first use (not bundled)

tmux plugins are managed by tpm through Oh my tmux!, which installs them when
tmux starts (`<prefix> I` to install, `<prefix> u` to update):

| Plugin | Purpose |
| --- | --- |
| [b0o/tmux-autoreload](https://github.com/b0o/tmux-autoreload) | reload the config when it's saved (needs `entr`) |
| [kristopolous/tmux-gentrify](https://github.com/kristopolous/tmux-gentrify) | `<prefix> M-x` cuts a pane, `<prefix> M-v` pastes it elsewhere |
| [rickstaa/tmux-notify](https://github.com/rickstaa/tmux-notify) | `<prefix> m` notifies when the pane's command finishes |

### Local files

| Path | What it is |
| --- | --- |
| `zsh/zshrc` | main zsh config |
| `zsh/zsh_aliases`, `zsh/zsh_functions` | aliases and functions (see [Features](#features)) |
| `zsh-custom/overrides.zsh` | tweaks applied after oh-my-zsh plugins load |
| `zsh-custom/themes/` | `evan` (default; adds `user@` to the prompt) and `kiwi` theme wrappers |
| `zsh-custom/plugins/nginx` | nginx site helpers |
| `zsh-custom/plugins/tmux-theme` | tmux-themepack helpers |
| `zsh-custom/completions/_shellenv_fast-theme` | `fast-theme` completion |
| `.tmux.conf.local` | tmux settings layered on Oh my tmux! |
| `tmux/tmux-colors` | interactive tmux colour picker (`tmuxtheme`) |
| `.vimrc` | vim config |
| `.inputrc` | readline config for bash, psql, mysql, python, ... |
| `install.sh`, `deploy.sh` | linking and release deployment (see [Setup](#setup)) |
| `archive.sh` | full-repo archive for manual copying |
| `scripts/build-release.sh` | builds the release tarball |

## Features

### zsh

**oh-my-zsh plugins.** Always loaded: `alias-finder`, `zsh-navigation-tools`
(`n-history`, `n-cd`, `n-kill`, ..., aliased as `nhistory`, `ncd`, `nkill`, ...),
`themes`, `battery`, `common-aliases`, `z` (jump to frequent directories),
`sudo` (Esc Esc prefixes `sudo`), `history`, `colored-man-pages`, `colorize`,
`globalias`, plus the bundled `zsh-autosuggestions`,
`fast-syntax-highlighting` and `zsh-completion-generator`.

Loaded only when the tool exists: `tmux` + `tmux-theme` (tmux), `systemd`
(systemctl), `debian` (apt), `yum`, `git`, `docker`.

**Overrides** (`zsh-custom/overrides.zsh`):

- `globalias` only expands words that look like global aliases (all caps,
  e.g. `RNS`, `VLA`), instead of on every space.
- `fast-theme <Tab>` lists shipped and your own (`~/.config/fsh/*.ini`) themes,
  marking the current one, in an arrow-key menu.
- `tmux` runs tmux directly (the plugin's `ta`, `ts`, `tl`, ... stay).
- `gsur` = `git submodule update --remote`; `yii` / `aii` install without prompting.

**Environment.**

- `PATH`/`MANPATH` are built only from directories that exist: `~/bin`,
  `~/.local/bin`, Go, Homebrew (including GNU coreutils), bun, Xcode CLT, plus
  `/freedom` and `/ptce` tool directories on those servers.
- `EDITOR`/`VISUAL` are vim, `GOPATH=~/go`, and `ls` uses GNU or BSD flags as
  appropriate.
- `zmv`, `zed`, `zcalc` and `predict-on` are autoloaded.

**Aliases** (`zsh/zsh_aliases`), by group:

- *files / ls*: `l`, `lt`, `ltt`, `lta`, `lc`, `lu`, `lx`, `lr`, `tree`; safe
  `cp`/`mv`/`rm` (`-iv`); `chx`, `ungz`
- *editing config*: `zshrc`, `vrc`, `valias`, `vfunc`, `vimrc`, `vmux`, `vmuxl`,
  `et`/`st` (edit/source the current theme), `soursh`
- *tmux*: `ts`, `ta`, `tad`, `tl`, `tkss`, `tksv`, `tso`, `tm`, `tmuxtheme`
- *apt*: `aptin`, `aptup`, `aptupup`, `apts`, `aptss`, `aptinfo`, `aptshow`
- *systemd*: `sc-daemon-reload`, `sc-reload-or-restart` / `sc-ror`
- *global* (expand anywhere): `RNS` (`| sort -nr`), `VLA`, `VM`, `NGA`, `NGE`, `FSL` (log paths)
- *servers*: `my`/`myd`/`mycdr`/`mycdrd` MySQL shells when `~/documents/<host>.cnf`
  exists; `my`/`myn` psql shells on FusionPBX/Nexus; `ptcerbt`
- *misc*: `where`/`which` (`type -a`), `whereami`, `sgrep`, `trl`/`tru`, `gsss`

**Functions** (`zsh/zsh_functions`), by group:

- *general*: `path`, `lsop [pattern]`, `bak <files>`, `sp-ce`/`sp_ce`
  (spaces → `-`/`_` in filenames), `rnf` (append a date to a filename), `targz`,
  `often`, `sysrec`, `f <ext>`, `t` (tail several files), `my_ps`, `pp`,
  `create_homedirs`
- *tmux*: helpers to script sessions, windows and panes, and `ptcew`/`ptcep`/
  `freedomv`/`arbw`/`arbp`/`nn` to open SSH sessions to servers in new
  windows or panes
- *databases*: `mycnf` (writes `~/documents/<host>.cnf` from the system's DB
  config and sets up `my`), `sqls`, `sqlad`, `perm`, `gperm`, `findccm`
- *FreeSWITCH / FusionPBX*: `fsreload`, `reg`, `sr`, `srp`, `sipport`, `active`
  (HA node), `fix` (www-data ownership)

**Local plugins.** `nginx`: `en`/`dis` enable and disable sites with
completion, `vhost` generates one from a template, `ngt` (test config), `ngr`
(restart).

### tmux

Oh my tmux! provides the base config and status bar. `.tmux.conf.local` loads
the upstream template from the submodule (so new upstream options arrive with
updates), then applies:

- prefix `C-b` only (no `C-a`); `<prefix> X` kills the pane, `<prefix> k` the window
- no-prefix navigation: Opt+arrows select panes; Ctrl+Shift+Left/Right (or H/L)
  switch windows; Ctrl+Shift+J/K select panes; Ctrl+Shift+Up/Down switch sessions
- window titles show 🔔 for bell and 🔍 for zoom
- default shell zsh when installed
- config reloads automatically on save (tmux-autoreload, when `entr` is installed)

**`tmuxtheme`** (`tmux/tmux-colors`) picks each of Oh my tmux!'s 17 theme
colours from a palette with a live preview of the status bar (fzf, or a
numbered menu), saves them to `tmux/theme.conf` and reloads tmux. That file is
untracked, kept by `deploy.sh` on update.

### vim

- Vundle plugins (fugitive, tmux-navigator, medic_chalk) are registered only
  when their directory exists, so a missing submodule never breaks vim.
- line numbers, 4-space indent, case-insensitive search, persistent undo
  (`/tmp/.vim-undo-dir`)
- `Ctrl+m` toggles line numbers, `Ctrl+n` relative numbers

### readline (`.inputrc`)

For bash, psql, mysql, python and other readline programs:

- Esc-f/Esc-b (and macOS Option-f/b) move by word
- case-insensitive completion that treats `-` and `_` as equal, lists matches
  on the first Tab, coloured by file type
- Up/Down search history for lines starting with what's typed
- no bell

## Releases and the changelog

- Every change gets a [changie](https://changie.dev) fragment (`changie new`)
  in `.changes/unreleased/`.
- `changie batch auto && changie merge` turns them into a version
  (`.changes/<version>.md`) and regenerates `CHANGELOG.md`.
- When that reaches `main`, `.github/workflows/release.yml` builds
  `shellenv.tar.gz` with `scripts/build-release.sh` (every tracked file,
  submodules included, plus `VERSION`; no `.git`), tags the commit and
  publishes a GitHub release marked latest, with the version's notes.
- The newest release is always at
  `https://github.com/shambles07/shellenv/releases/latest/download/shellenv.tar.gz`
  (its checksum at the same URL plus `.sha256`), which is what `deploy.sh`
  downloads.
