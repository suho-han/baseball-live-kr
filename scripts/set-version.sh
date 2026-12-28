#!/usr/bin/env bash
# Sets the app and backend version together and raises the macOS build number.
#
#   ./scripts/set-version.sh auto     Next PATCH version (see next-version.sh)
#   ./scripts/set-version.sh 0.2.0    Explicit version, for large changes only
set -euo pipefail

cd "$(dirname "${BASH_SOURCE[0]}")/.."

version="${1:-}"
if [[ "$version" == "auto" ]]; then
  version="$(./scripts/next-version.sh)"
fi
if [[ ! "$version" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]]; then
  echo "Usage: ./scripts/set-version.sh auto|X.Y.Z" >&2
  exit 1
fi

# Sparkle compares build numbers, so every release needs a higher one.
build="$(sed -n 's/^ *CURRENT_PROJECT_VERSION: *\([0-9][0-9]*\).*/\1/p' project.yml | head -n 1)"
build=$((build + 1))
export version build

perl -pi -e 's/^(\s*MARKETING_VERSION: ).*/$1$ENV{version}/; s/^(\s*CURRENT_PROJECT_VERSION: ).*/$1$ENV{build}/' project.yml
perl -pi -e 's/(MARKETING_VERSION = )[^;]+;/$1$ENV{version};/; s/(CURRENT_PROJECT_VERSION = )[^;]+;/$1$ENV{build};/' \
  BaseballLiveKR.xcodeproj/project.pbxproj
perl -pi -e "s/(backendVersion = ')[^']+/\$1\$ENV{version}/" backend-spike/src/version.ts
# Only the package's own version: one entry in package.json, the first two in the lock file.
perl -pi -e 's/("version": ")[^"]+/$1$ENV{version}/ if !$done && /"version"/ && ($done = 1)' backend-spike/package.json
perl -pi -e 's/("version": ")[^"]+/$1$ENV{version}/ if /"version"/ && $seen++ < 2' backend-spike/package-lock.json

./scripts/check-version.sh >/dev/null
echo "Version ${version}, build ${build}"
