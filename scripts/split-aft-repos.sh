#!/usr/bin/env bash
# Splits each aft-* folder into its own history with `git subtree split`, so it can be
# pushed to the repository AFT reads (AFT needs each repository's content at the root).
#
# Usage:
#   scripts/split-aft-repos.sh                         # create aft-split/<folder> branches
#   scripts/split-aft-repos.sh --push --owner <owner>  # also push them to <owner>/<folder>
#
# Options:
#   --owner <owner>     GitHub owner of the AFT repositories (required with --push)
#   --branch <name>     Branch AFT reads (default: main)
#   --remote-base <url> Base URL (default: https://github.com); for SSH use git@github.com:
#   --push              Push each split branch to <remote-base>/<owner>/<folder>.git
set -euo pipefail

folders=(
  aft-account-request
  aft-global-customizations
  aft-account-customizations
  aft-account-provisioning-customizations
)

owner=""
branch="main"
remote_base="https://github.com"
push=false

while [ $# -gt 0 ]; do
  case "$1" in
    --owner) owner="$2"; shift 2 ;;
    --branch) branch="$2"; shift 2 ;;
    --remote-base) remote_base="$2"; shift 2 ;;
    --push) push=true; shift ;;
    -h|--help) sed -n '2,14p' "$0"; exit 0 ;;
    *) echo "unknown argument: $1" >&2; exit 2 ;;
  esac
done

if $push && [ -z "$owner" ]; then
  echo "--push needs --owner" >&2
  exit 2
fi

cd "$(git rev-parse --show-toplevel)"

if ! git diff --quiet || ! git diff --cached --quiet; then
  echo "commit or stash your changes first: git subtree split only sees commits" >&2
  exit 1
fi

for folder in "${folders[@]}"; do
  if [ ! -d "$folder" ]; then
    echo "skip $folder: not found"
    continue
  fi

  split_branch="aft-split/$folder"
  commit=$(git subtree split --prefix="$folder" --branch="$split_branch" 2>/dev/null | tail -n1)
  echo "$folder -> $split_branch ($commit)"

  if $push; then
    case "$remote_base" in
      *:) url="${remote_base}${owner}/${folder}.git" ;;
      *) url="${remote_base}/${owner}/${folder}.git" ;;
    esac
    git push "$url" "$split_branch:refs/heads/$branch"
  fi
done
