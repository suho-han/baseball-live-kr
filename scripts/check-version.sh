#!/usr/bin/env bash
# Prints the project version, or fails when the app and backend versions differ.
set -euo pipefail

cd "$(dirname "${BASH_SOURCE[0]}")/.."

version="$(sed -n 's/^ *MARKETING_VERSION: *\([0-9.]*\).*/\1/p' project.yml | head -n 1)"
build="$(sed -n 's/^ *CURRENT_PROJECT_VERSION: *\([0-9]*\).*/\1/p' project.yml | head -n 1)"
failed=0

expect() {
  local place="$1" wanted="$2" actual="$3"
  if [[ "$actual" != "$wanted" ]]; then
    printf '%s has "%s", but project.yml has "%s".\n' "$place" "$actual" "$wanted" >&2
    failed=1
  fi
}

project_values() {
  sed -n "s/.*$1 = \\([^;]*\\);.*/\\1/p" BaseballLiveKR.xcodeproj/project.pbxproj | sort -u
}

expect 'Xcode project MARKETING_VERSION' "$version" "$(project_values MARKETING_VERSION)"
expect 'Xcode project CURRENT_PROJECT_VERSION' "$build" "$(project_values CURRENT_PROJECT_VERSION)"
expect 'backend-spike/src/version.ts' "$version" "$(sed -n "s/.*backendVersion = '\\([^']*\\)'.*/\\1/p" backend-spike/src/version.ts)"
expect 'backend-spike/package.json' "$version" "$(node -p 'require("./backend-spike/package.json").version')"
expect 'backend-spike/package-lock.json' "$version" "$(node -p 'require("./backend-spike/package-lock.json").version')"

if ((failed)); then
  echo 'Run: ./scripts/set-version.sh auto|X.Y.Z' >&2
  exit 1
fi

echo "$version"
