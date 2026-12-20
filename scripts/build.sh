#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-2.0-or-later
set -euo pipefail
export LC_ALL=C
die() { printf '%s\n' "$*" >&2; exit 1; }
[[ $# = 1 && $EUID != 0 ]] || die 'Usage (unprivileged): bash scripts/build.sh NEW_WORK_DIRECTORY'
repo=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
(cd "$repo" && sha256sum --strict -c SHA256SUMS)
source /etc/os-release
[[ $ID = ubuntu && $VERSION_CODENAME = stonking && $(dpkg --print-architecture) = amd64 ]] || die 'Only tested Ubuntu 26.10 amd64.'
old=51.0-1ubuntu3
new=51.0-1ubuntu3+haiyan1
pkgs=(gir1.2-mutter-51 libmutter-51-0 mutter-common mutter-common-bin)
for p in "${pkgs[@]}"; do
  [[ $(dpkg-query -W -f='${db:Status-Status} ${Version}' "$p") = "installed $old" ]] || die "Unexpected installed version: $p"
done
test ! -e "$1" || die 'Use a new work directory; do not overwrite existing rollback files.'
mkdir -p -- "$1"
work=$(cd -- "$1" && pwd)
mkdir "$work/rollback" "$work/source"
cd "$work/rollback"
for p in "${pkgs[@]}"; do
  apt-mark showauto "$p" >> auto.txt
  apt-mark showmanual "$p" >> manual.txt
  apt download "$p=$old"
done
shopt -s nullglob
debs=( *.deb )
[[ ${#debs[@]} = 4 ]] || die 'Expected exactly 4 original DEBs'
for p in "${pkgs[@]}"; do
  matches=0
  for f in "${debs[@]}"; do
    if [[ $(dpkg-deb -f "$f" Package) = "$p" && $(dpkg-deb -f "$f" Version) = "$old" ]]; then matches=$((matches+1)); fi
  done
  [[ $matches = 1 ]] || die "Rollback package missing/duplicate: $p"
done
sha256sum -- "${debs[@]}" > SHA256SUMS
sha256sum -c SHA256SUMS
cd "$work/source"
apt-get source "mutter=$old"
cd mutter-51.0
[[ $(dpkg-parsechangelog -S Version) = "$old" ]] || die 'Wrong source version'
patch --dry-run --fuzz=0 -p1 < "$repo/patches/kms-connector-reference.patch"
# Quilt applies this after the already-extracted Ubuntu patches.
test -f debian/patches/series || die 'Missing quilt series'
test ! -e debian/patches/local-kms-connector-reference.patch || die 'Patch already present'
cp "$repo/patches/kms-connector-reference.patch" debian/patches/local-kms-connector-reference.patch
printf '\n%s\n' local-kms-connector-reference.patch >> debian/patches/series
DEBFULLNAME="Local KMS builder" DEBEMAIL="local-builder@localhost" dch --force-distribution --distribution stonking --newversion "$new" "Transfer connector reference into the KMS implementation task (local experiment, LP #2170900)."
[[ $(dpkg-parsechangelog -S Version) = "$new" ]] || die 'Version update failed'
# Ensure caller environment cannot inadvertently disable tests.
unset DEB_BUILD_OPTIONS DEB_BUILD_PROFILES
dpkg-buildpackage -us -uc -b -j"${JOBS:-4}" 2>&1 | tee "$work/build.log"
cd "$work/source"
selected=()
for p in "${pkgs[@]}"; do
  matches=0
  for f in *.deb; do
    if [[ $(dpkg-deb -f "$f" Package) = "$p" && $(dpkg-deb -f "$f" Version) = "$new" ]]; then matches=$((matches+1)); selected+=("$f"); fi
  done
  [[ $matches = 1 ]] || die "Built package missing/duplicate: $p"
done
sha256sum -- "${selected[@]}" > SHA256SUMS
sha256sum --strict -c SHA256SUMS
grep -E '^(Ok:|Fail:|Skipped:|Timeout:)' "$work/build.log" || true
printf 'Build finished. Review full test log: %s/build.log\n' "$work"
