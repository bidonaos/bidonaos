#!/bin/sh
# Build the complete BidonaOS 1.0.0 installer ISO from a prepared base root.
#
# The base root must be a glibc/systemd bootstrap root (from
# bootstrap/bootstrap.sh with bootstrap/conf). This wrapper installs the live
# packages into it with scripts/build-live-root.sh and then assembles the ISO
# with iso/build-iso.sh.
set -eu

OS_ROOT=$(cd -- "$(dirname -- "$0")/.." && pwd)
REPO_ROOT=${BIDONAOS_PACKAGES_REPO:-}
if [ -z "$REPO_ROOT" ]; then
    for candidate in "$OS_ROOT/../bidonaos-packages" "$OS_ROOT/../BidonaOS-packages" "$OS_ROOT"; do
        if [ -d "$candidate/core" ] && [ -d "$candidate/extra" ] && [ -d "$candidate/wayland" ]; then
            REPO_ROOT=$candidate
            break
        fi
    done
fi
[ -n "$REPO_ROOT" ] || REPO_ROOT="$OS_ROOT/../bidonaos-packages"
ROOT=""
OUTPUT=""
JOBS=4
SOURCE_CACHE=${XDG_CACHE_HOME:-"$HOME/.cache"}/bidonov/sources
ISO_WORKDIR=""
SKIP_PACKAGES=0
BINARY_REPO=""
BINARY_REPO_URL=""
LIVE_FORMAT=""

usage() {
    cat >&2 <<EOF
Usage: ${0##*/} --root ROOT --output FILE.iso [options]

  --root ROOT            prepared glibc/systemd base root
  --output FILE          output ISO path (required)
  --repo DIR             recipe repository (default: $BIDONAOS_PACKAGES_REPO or sibling bidonaos-packages)
  --source-cache DIR     bidonov source cache
  --jobs N               build jobs, capped at 4 (default: 4)
  --iso-workdir DIR      ISO staging directory (default: next to output)
  --binary-repo DIR      optional local binary package repository to embed in the ISO
  --binary-repo-url URL  optional HTTP(S) binary package repository base URL
  --live-format FMT      live root format: initramfs (default) or squashfs
  --skip-live-packages   do not run scripts/build-live-root.sh first
EOF
    exit 2
}

while [ "$#" -gt 0 ]; do
    case $1 in
        --root) [ "$#" -ge 2 ] || usage; ROOT=$2; shift 2 ;;
        --output) [ "$#" -ge 2 ] || usage; OUTPUT=$2; shift 2 ;;
        --repo) [ "$#" -ge 2 ] || usage; REPO_ROOT=$2; shift 2 ;;
        --source-cache) [ "$#" -ge 2 ] || usage; SOURCE_CACHE=$2; shift 2 ;;
        --jobs) [ "$#" -ge 2 ] || usage; JOBS=$2; shift 2 ;;
        --iso-workdir) [ "$#" -ge 2 ] || usage; ISO_WORKDIR=$2; shift 2 ;;
        --binary-repo) [ "$#" -ge 2 ] || usage; BINARY_REPO=$2; shift 2 ;;
        --binary-repo-url) [ "$#" -ge 2 ] || usage; BINARY_REPO_URL=$2; shift 2 ;;
        --live-format) [ "$#" -ge 2 ] || usage; LIVE_FORMAT=$2; shift 2 ;;
        --skip-live-packages) SKIP_PACKAGES=1; shift ;;
        -h|--help) usage ;;
        *) printf 'Unknown argument: %s\n' "$1" >&2; usage ;;
    esac
done

[ -n "$ROOT" ] || usage
[ -n "$OUTPUT" ] || usage
REPO_ROOT=$(cd -- "$REPO_ROOT" && pwd)
ROOT=$(cd -- "$ROOT" && pwd)

if [ "$SKIP_PACKAGES" = 0 ]; then
    printf '==> Installing live packages into %s\n' "$ROOT"
    "$OS_ROOT/scripts/build-live-root.sh" \
        --root "$ROOT" \
        --repo "$REPO_ROOT" \
        --source-cache "$SOURCE_CACHE" \
        --jobs "$JOBS"
fi

set -- --seed-root "$ROOT" --output "$OUTPUT" --repo "$REPO_ROOT"
if [ -n "$ISO_WORKDIR" ]; then
    set -- "$@" --workdir "$ISO_WORKDIR"
fi
if [ -n "$BINARY_REPO" ]; then
    set -- "$@" --binary-repo "$BINARY_REPO"
fi
if [ -n "$BINARY_REPO_URL" ]; then
    set -- "$@" --binary-repo-url "$BINARY_REPO_URL"
fi
if [ -n "$LIVE_FORMAT" ]; then
    set -- "$@" --live-format "$LIVE_FORMAT"
fi
printf '==> Assembling installer ISO %s\n' "$OUTPUT"
exec "$OS_ROOT/iso/build-iso.sh" "$@"
