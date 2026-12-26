#!/usr/bin/env bash
# Prints the next release version (e.g. "0.1.3") from the Conventional Commits
# since the latest vX.Y.Z tag. Details go to stderr.
#
# While the major version is 0, feat, fix, perf and breaking commits all bump
# PATCH. MINOR (0.2.0) is reserved for large changes and is only chosen by hand:
#   ./scripts/set-version.sh 0.2.0
# If only chore/docs/refactor/test/ci commits landed, there is nothing to release.
set -euo pipefail

cd "$(dirname "${BASH_SOURCE[0]}")/.."

latest_tag="$(git tag --list 'v*' | grep -E '^v[0-9]+\.[0-9]+\.[0-9]+$' | sort -t. -k1.2,1n -k2,2n -k3,3n | tail -n 1 || true)"
if [[ -z "$latest_tag" ]]; then
  echo "No vX.Y.Z tag found. Run: git fetch --tags" >&2
  exit 1
fi

IFS='.' read -r major minor patch <<<"${latest_tag#v}"
if [[ "$major" != "0" ]]; then
  echo "This rule only covers 0.x versions. Update scripts/next-version.sh for ${latest_tag}." >&2
  exit 1
fi

# The pattern stays in a variable because bash cannot parse it inline.
releasable='^(feat|fix|perf)(\([^)]*\))?!?: |^[a-zA-Z]+(\([^)]*\))?!: '
count=0
while IFS= read -r sha; do
  [[ -n "$sha" ]] || continue
  subject="$(git show -s --format=%s "$sha")"
  body="$(git show -s --format=%b "$sha")"
  if [[ "$subject" =~ $releasable || "$body" == *"BREAKING CHANGE"* ]]; then
    count=$((count + 1))
  fi
done < <(git log "${latest_tag}..HEAD" --no-merges --format=%H)

if ((count == 0)); then
  echo "No feat, fix, perf or breaking commits since ${latest_tag}; nothing to release." >&2
  exit 1
fi

echo "${latest_tag} -> v${major}.${minor}.$((patch + 1)) (${count} releasable commits)" >&2
echo "${major}.${minor}.$((patch + 1))"
