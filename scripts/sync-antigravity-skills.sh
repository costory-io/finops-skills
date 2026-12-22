#!/usr/bin/env bash
# Regenerate plugins/costory-antigravity/skills from plugins/costory/skills.
# Edit skills only in plugins/costory/skills, then run this script.
# A real copy (not symlinks): marketplace installers often do not follow symlinks.
#
# Usage:
#   scripts/sync-antigravity-skills.sh          # copy, deleting extras in the destination
#   scripts/sync-antigravity-skills.sh --check  # exit non-zero if the trees differ
set -euo pipefail

root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
src="${root}/plugins/costory/skills"
dst="${root}/plugins/costory-antigravity/skills"

usage() {
  echo "usage: scripts/sync-antigravity-skills.sh [--check]" >&2
  exit 2
}

check=0
if [[ $# -gt 1 ]]; then
  usage
fi
if [[ $# -eq 1 ]]; then
  case "$1" in
    --check) check=1 ;;
    *) usage ;;
  esac
fi

if [[ ! -d "$src" ]]; then
  echo "missing source tree: plugins/costory/skills" >&2
  exit 1
fi

if [[ "$check" -eq 1 ]]; then
  # diff follows symlinks, so a link to identical content would pass below.
  if [[ -d "$dst" ]] && [[ -n "$(find "$dst" -type l -print -quit)" ]]; then
    echo "plugins/costory-antigravity/skills contains symlinks; it must be a real copy." >&2
    echo "run scripts/sync-antigravity-skills.sh" >&2
    exit 1
  fi
  if [[ ! -d "$dst" ]] || ! diff -rq "$src" "$dst" >/dev/null; then
    echo "plugins/costory-antigravity/skills does not match plugins/costory/skills." >&2
    echo "run scripts/sync-antigravity-skills.sh" >&2
    if [[ -d "$dst" ]]; then
      diff -rq "$src" "$dst" >&2 || true
    else
      echo "missing destination tree: plugins/costory-antigravity/skills" >&2
    fi
    exit 1
  fi
  exit 0
fi

if ! command -v rsync >/dev/null 2>&1; then
  echo "rsync is required. Install it, then run scripts/sync-antigravity-skills.sh" >&2
  exit 1
fi

mkdir -p "$dst"
# --copy-links writes the file a symlink points at, so the destination
# stays a real tree even if the source later contains a symlink.
rsync -a --delete --copy-links --no-owner --no-group "$src/" "$dst/"
