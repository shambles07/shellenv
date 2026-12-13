#!/bin/sh
# Build the deployable release tarball from a git checkout.
#
#   scripts/build-release.sh <version> [outdir]
#
# Writes <outdir>/shellenv.tar.gz (default outdir: dist/) and a matching
# shellenv.tar.gz.sha256. The archive unpacks into a single top-level
# shellenv/ directory containing every tracked file, submodules included,
# plus a VERSION file. .git is left out, so install.sh skips the submodule
# update when run from an unpacked release.
#
# Submodules must be checked out first:
#   git submodule update --init --recursive
set -eu

version=${1:?usage: $0 <version> [outdir]}
SHELLENV=$(cd "$(dirname "$0")/.." && pwd)
outdir=$(mkdir -p "${2:-$SHELLENV/dist}" && cd "${2:-$SHELLENV/dist}" && pwd)

stage=$(mktemp -d)
trap 'rm -rf "$stage"' EXIT
mkdir "$stage/shellenv"

# copy every tracked file (submodules included), preserving symlinks and modes
cd "$SHELLENV"
git ls-files -z --recurse-submodules \
    | tar --null -T - -cf - \
    | tar -xf - -C "$stage/shellenv"
printf '%s\n' "$version" > "$stage/shellenv/VERSION"

# reproducible-ish: fixed owner, sorted entries
tar --sort=name --owner=0 --group=0 --numeric-owner \
    -czf "$outdir/shellenv.tar.gz" -C "$stage" shellenv
(cd "$outdir" && sha256sum shellenv.tar.gz > shellenv.tar.gz.sha256)

echo "built $outdir/shellenv.tar.gz ($version, $(du -h "$outdir/shellenv.tar.gz" | cut -f1))"
