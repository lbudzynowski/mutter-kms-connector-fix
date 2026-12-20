#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-2.0-or-later
set -euo pipefail
export LC_ALL=C
die() { printf '%s\n' "$*" >&2; exit 1; }
[[ $# = 2 ]] || die 'Usage: bash scripts/packages.sh WORK_DIRECTORY install|rollback'
work=$(cd -- "$1" && pwd)
mode=$2
old=51.0-1ubuntu3
new=51.0-1ubuntu3+haiyan1
source /etc/os-release
[[ $ID = ubuntu && $VERSION_CODENAME = stonking && $(dpkg --print-architecture) = amd64 ]] || die 'Unsupported system'
pkgs=(gir1.2-mutter-51 libmutter-51-0 mutter-common mutter-common-bin)
(cd "$work/rollback" && sha256sum -c SHA256SUMS)
opts=(--no-remove)
case $mode in
 install) before=$old; target=$new; dir="$work/source";;
 rollback) before=$new; target=$old; dir="$work/rollback"; opts+=(--allow-downgrades);;
 *) die 'Invalid mode';;
esac
files=()
shopt -s nullglob
for p in "${pkgs[@]}"; do
  [[ $(dpkg-query -W -f='${db:Status-Status} ${Version}' "$p") = "installed $before" ]] || die "Unexpected current version: $p"
  matches=()
  for f in "$dir"/*.deb; do
    if [[ $(dpkg-deb -f "$f" Package) = "$p" && $(dpkg-deb -f "$f" Version) = "$target" ]]; then matches+=("$f"); fi
  done
  [[ ${#matches[@]} = 1 ]] || die "Missing or duplicate package: $p"
  files+=("${matches[0]}")
done
# Require manifests for both the rollback and the selected package set.
(cd "$dir" && sha256sum --strict -c SHA256SUMS)
expected=$(printf '%s\n' "${pkgs[@]}" | sort)
actual_files=$(for f in "${files[@]}"; do basename "$f"; done | sort)
manifest_files=$(awk '{print $2}' "$dir/SHA256SUMS" | sort)
[[ "$manifest_files" = "$actual_files" ]] || die 'Manifest must list exactly the four selected package archives'
plan=$(apt-get -s "${opts[@]}" install "${files[@]}")
printf '%s\n' "$plan"
if grep -Eq '^(Remv|Purg) ' <<< "$plan"; then die 'Unexpected removal in plan'; fi
actual=$(awk '/^Inst / {sub(/:amd64$/, "", $2); print $2}' <<< "$plan" | sort)
[[ "$actual" = "$expected" ]] || die 'Unexpected APT install/upgrade plan; stop'
printf '\nFour expected package operations only. Verify the version rows above.\n'
printf 'After verifying the plan, run this checksum command immediately before the manual install:\n'
printf '(cd %q && sha256sum --strict -c SHA256SUMS)\n' "$dir"
printf '\nReview simulation carefully. If only expected packages change, from local TTY run:\n'
printf ' %q' sudo apt-get "${opts[@]}" install "${files[@]}"
printf '\nThen reboot after saving work. No changes were made by this helper.\n'
