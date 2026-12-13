#!/bin/sh
# Deploy shellenv from its latest GitHub release onto this system.
#
#   curl -fsSL https://raw.githubusercontent.com/shambles07/shellenv/main/deploy.sh | sh
#   curl -fsSL https://raw.githubusercontent.com/shambles07/shellenv/main/deploy.sh | sh -s -- --version v0.1.0
#   ~/shellenv/deploy.sh            # update an existing release install
#
# Steps:
#   1. install missing packages (zsh, tmux, vim, git; entr and fzf when
#      available) with apt-get, dnf, yum or brew       (skip: --no-packages)
#   2. download shellenv.tar.gz and verify its sha256
#   3. unpack it to ~/shellenv (--dir); anything already there is renamed to
#      <dir>.orig.<timestamp>, never deleted; a git checkout there is refused
#      unless --force. tmux/theme.conf (from tmux-colors) is carried over.
#   4. run install.sh to link the dotfiles into $HOME
#   5. offer to make zsh the login shell                (skip: --no-chsh)
#
# Run with --help for all options.
set -eu

REPO=shambles07/shellenv
ASSET=shellenv.tar.gz

usage() {
    cat <<EOF
usage: deploy.sh [options]

  -v, --version <tag>  release to install (default: latest; env SHELLENV_VERSION)
  -d, --dir <path>     install directory (default: ~/shellenv; env SHELLENV_DIR)
  -f, --force          reinstall even if up to date; replace a git checkout
  -y, --yes            don't ask: change the login shell to zsh without prompting
      --no-packages    don't install system packages
      --no-chsh        don't change the login shell
  -h, --help           show this help
EOF
}

say() { printf '==> %s\n' "$*"; }
warn() { printf 'warning: %s\n' "$*" >&2; }
die() { printf 'error: %s\n' "$*" >&2; exit 1; }
have() { command -v "$1" >/dev/null 2>&1; }
# is there a terminal to prompt on? (stdin may be the piped script)
tty_ok() { (: < /dev/tty) 2>/dev/null; }

# ask <question>: yes/no prompt on the terminal (stdin may be the piped script)
ask() {
    [ "$assume_yes" = 1 ] && return 0
    tty_ok || return 1
    printf '%s [y/N] ' "$1" > /dev/tty
    read -r reply < /dev/tty || return 1
    case $reply in [yY]*) return 0 ;; *) return 1 ;; esac
}

# run a command as root (directly, or through sudo)
as_root() {
    if [ "$(id -u)" = 0 ]; then
        "$@"
    elif have sudo; then
        sudo "$@"
    else
        return 1
    fi
}

# fetch <url> <file>
fetch() {
    if have curl; then
        curl -fsSL --retry 3 -o "$2" "$1"
    elif have wget; then
        wget -q -O "$2" "$1"
    else
        die "need curl or wget to download releases"
    fi
}

# sha256 of a file
sha256() {
    if have sha256sum; then
        sha256sum "$1" | cut -d' ' -f1
    elif have shasum; then
        shasum -a 256 "$1" | cut -d' ' -f1
    else
        die "need sha256sum or shasum to verify the download"
    fi
}

install_packages() {
    # package names match the commands, except vim on dnf/yum (vim-enhanced)
    required="zsh tmux vim git"
    optional="entr fzf"

    if have apt-get; then
        pm=apt-get
    elif have dnf; then
        pm=dnf
    elif have yum; then
        pm=yum
    elif have brew; then
        pm=brew
    else
        warn "no supported package manager (apt-get, dnf, yum, brew); install manually: $required ($optional optional)"
        return 0
    fi

    missing=
    for cmd in $required $optional; do
        have "$cmd" || missing="$missing $cmd"
    done
    if [ -z "$missing" ]; then
        say "packages: all present"
        return 0
    fi
    say "packages: installing$missing with $pm"

    # brew runs as the user; the others need root
    if [ "$pm" = brew ]; then
        run=
    elif [ "$(id -u)" = 0 ]; then
        run=
    elif have sudo; then
        run=sudo
    else
        warn "not root and no sudo: install manually:$missing"
        return 0
    fi

    [ "$pm" = apt-get ] && $run apt-get update -qq || true

    log=$tmp/packages.log
    for cmd in $missing; do
        pkg=$cmd
        case "$pm:$cmd" in
            dnf:vim | yum:vim) pkg=vim-enhanced ;;
        esac
        # apt: keep existing config files instead of prompting about them
        case "$pm" in
            apt-get) $run env DEBIAN_FRONTEND=noninteractive apt-get install -y -qq \
                         -o Dpkg::Options::=--force-confdef \
                         -o Dpkg::Options::=--force-confold "$pkg" ;;
            dnf | yum) $run "$pm" install -y -q "$pkg" ;;
            brew) brew install --quiet "$pkg" ;;
        esac > "$log" 2>&1 || {
            case " $optional " in
                *" $cmd "*) warn "optional package $pkg not installed (it may need an extra repo, e.g. EPEL)" ;;
                *) warn "could not install $pkg:"; tail -n 5 "$log" | sed 's/^/    /' >&2 ;;
            esac
        }
    done
}

change_shell() {
    zsh_path=$(command -v zsh 2>/dev/null) || {
        warn "zsh not installed; login shell left unchanged"
        return 0
    }
    user=$(id -un)
    current=
    if have getent; then
        current=$(getent passwd "$user" | cut -d: -f7)
    elif have dscl; then
        current=$(dscl . -read "/Users/$user" UserShell 2>/dev/null | sed 's/^UserShell: //')
    fi
    current=${current:-${SHELL:-}}
    case $current in
        */zsh) say "login shell is already zsh"; return 0 ;;
    esac

    if ! ask "Change login shell for $user from ${current:-unknown} to $zsh_path?"; then
        say "login shell unchanged (run: chsh -s $zsh_path)"
        return 0
    fi
    if [ -f /etc/shells ] && ! grep -qx "$zsh_path" /etc/shells; then
        printf '%s\n' "$zsh_path" | as_root tee -a /etc/shells >/dev/null \
            || { warn "could not add $zsh_path to /etc/shells"; return 0; }
    fi
    # chsh prompts for the password: give it the terminal
    if tty_ok; then
        chsh -s "$zsh_path" < /dev/tty || as_root chsh -s "$zsh_path" "$user" || warn "chsh failed"
    else
        as_root chsh -s "$zsh_path" "$user" || warn "chsh failed (run: chsh -s $zsh_path)"
    fi
}

main() {
    version=${SHELLENV_VERSION:-latest}
    dir=${SHELLENV_DIR:-$HOME/shellenv}
    force=0
    assume_yes=0
    packages=1
    chsh=1

    while [ $# -gt 0 ]; do
        case $1 in
            -v | --version) [ $# -ge 2 ] || die "$1 needs a value"; version=$2; shift ;;
            --version=*) version=${1#*=} ;;
            -d | --dir) [ $# -ge 2 ] || die "$1 needs a value"; dir=$2; shift ;;
            --dir=*) dir=${1#*=} ;;
            -f | --force) force=1 ;;
            -y | --yes) assume_yes=1 ;;
            --no-packages) packages=0 ;;
            --no-chsh) chsh=0 ;;
            -h | --help) usage; exit 0 ;;
            *) usage >&2; die "unknown option: $1" ;;
        esac
        shift
    done

    # make --dir absolute (it may not exist yet)
    case $dir in /*) ;; *) dir=$(pwd)/$dir ;; esac
    dir=${dir%/}

    tmp=$(mktemp -d "${TMPDIR:-/tmp}/shellenv-deploy.XXXXXX")
    trap 'rm -rf "$tmp"' EXIT INT TERM

    [ "$packages" = 1 ] && install_packages
    have tar || die "need tar to unpack the release"
    have gzip || die "need gzip to unpack the release"

    case $version in
        latest) base=https://github.com/$REPO/releases/latest/download ;;
        *) base=https://github.com/$REPO/releases/download/$version ;;
    esac

    say "downloading $version release"
    fetch "$base/$ASSET" "$tmp/$ASSET" || die "download failed: $base/$ASSET"
    fetch "$base/$ASSET.sha256" "$tmp/$ASSET.sha256" || die "download failed: $base/$ASSET.sha256"
    expected=$(cut -d' ' -f1 < "$tmp/$ASSET.sha256")
    actual=$(sha256 "$tmp/$ASSET")
    [ "$expected" = "$actual" ] || die "checksum mismatch for $ASSET (expected $expected, got $actual)"

    mkdir "$tmp/unpack"
    tar -xzf "$tmp/$ASSET" -C "$tmp/unpack"
    [ -f "$tmp/unpack/shellenv/install.sh" ] || die "unexpected archive layout"
    new_version=$(cat "$tmp/unpack/shellenv/VERSION")

    installed=
    [ -f "$dir/VERSION" ] && installed=$(cat "$dir/VERSION")

    if [ "$installed" = "$new_version" ] && [ "$force" = 0 ]; then
        say "$dir is already $new_version"
    else
        if [ -e "$dir/.git" ] && [ "$force" = 0 ]; then
            die "$dir is a git checkout; update it with git, or rerun with --force to replace it with the release"
        fi
        if [ -e "$dir" ] || [ -L "$dir" ]; then
            backup=$dir.orig.$(date +%Y%m%d_%H%M%S)
            say "moving existing $dir to $backup"
            # keep local, untracked settings
            if [ -f "$dir/tmux/theme.conf" ]; then
                cp -p "$dir/tmux/theme.conf" "$tmp/unpack/shellenv/tmux/theme.conf"
            fi
            mv "$dir" "$backup"
        fi
        say "installing ${installed:+$installed -> }$new_version to $dir"
        mkdir -p "$(dirname "$dir")"
        mv "$tmp/unpack/shellenv" "$dir"
    fi

    sh "$dir/install.sh"

    [ "$chsh" = 1 ] && change_shell

    say "shellenv $new_version deployed to $dir"
}

# everything runs from here, so a truncated `curl | sh` download does nothing
main "$@"
