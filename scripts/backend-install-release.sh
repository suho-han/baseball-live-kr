#!/usr/bin/env bash
# Runs on the backend server. Installs one backend archive, and goes back to the previous
# release when the new one does not become healthy.
#
# Usage: backend-install-release.sh <archive> <release name>
# Exit codes: 0 deployed, 1 nothing was changed, 2 unhealthy and rolled back.
set -euo pipefail

ARCHIVE_PATH="${1:?archive path is required}"
RELEASE_NAME="${2:?release name is required}"
INSTALL_ROOT="${INSTALL_ROOT:-$HOME/baseball-live-kr-backend}"
SERVICE_NAME="${SERVICE_NAME:-baseball-live-kr-backend}"
PORT="${PORT:-17361}"
HEALTH_URL="${HEALTH_URL:-http://127.0.0.1:${PORT}/v1/health}"
HEALTH_ATTEMPTS="${HEALTH_ATTEMPTS:-30}"

for command_name in curl jq tar npm node systemctl; do
  if ! command -v "${command_name}" >/dev/null 2>&1; then
    echo "${command_name} is required on the remote backend server." >&2
    exit 1
  fi
done

releases_dir="${INSTALL_ROOT}/releases"
current_link="${INSTALL_ROOT}/current"
release_dir="${releases_dir}/${RELEASE_NAME//\//_}"
# A folder that already exists may be the one to go back to, so it is never replaced.
if [[ -e "${release_dir}" ]]; then
  release_dir="${release_dir}-$(date +%Y%m%d%H%M%S)"
fi
release_tmp="${release_dir}.tmp"

cleanup() {
  rm -rf "${release_tmp}"
}
trap cleanup EXIT

mkdir -p "${release_tmp}"
tar -xzf "${ARCHIVE_PATH}" -C "${release_tmp}"
(cd "${release_tmp}" && npm ci --omit=dev)
chmod +x "${release_tmp}/run-backend.command"
new_version="$(node -p 'require(process.argv[1]).version' "${release_tmp}/package.json")"
mv "${release_tmp}" "${release_dir}"

previous_dir=""
if [[ -L "${current_link}" ]]; then
  previous_dir="$(readlink -f "${current_link}" || true)"
fi

switch_to() {
  ln -sfn "$1" "${current_link}.next"
  mv -Tf "${current_link}.next" "${current_link}"
  systemctl --user daemon-reload
  systemctl --user restart "${SERVICE_NAME}.service"
}

# Pass a version to make sure that the answer comes from the new release.
wait_until_healthy() {
  local expected_version="${1:-}"
  local answer version

  for ((attempt = 0; attempt < HEALTH_ATTEMPTS; attempt++)); do
    if answer="$(curl -fsS --max-time 2 "${HEALTH_URL}" 2>/dev/null)"; then
      version="$(jq -r '.version // empty' <<<"${answer}" 2>/dev/null || true)"
      if [[ -z "${expected_version}" || "${version}" == "${expected_version}" ]]; then
        return 0
      fi
    fi
    sleep 1
  done

  return 1
}

if switch_to "${release_dir}" && wait_until_healthy "${new_version}"; then
  echo "Deployed backend ${new_version} from ${release_dir}."
  exit 0
fi

echo "Backend ${new_version} did not become healthy at ${HEALTH_URL}." >&2
systemctl --user status "${SERVICE_NAME}.service" --no-pager >&2 || true
journalctl --user -u "${SERVICE_NAME}.service" -n 120 --no-pager >&2 || true

if [[ -z "${previous_dir}" || ! -d "${previous_dir}" ]]; then
  echo "There is no previous release to go back to." >&2
  exit 2
fi

if switch_to "${previous_dir}" && wait_until_healthy; then
  echo "Went back to ${previous_dir}." >&2
else
  echo "The previous release ${previous_dir} is not healthy either." >&2
fi
exit 2
