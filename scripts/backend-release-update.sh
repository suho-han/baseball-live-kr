#!/usr/bin/env bash
set -euo pipefail

CONFIG_FILE="${CONFIG_FILE:-$HOME/.config/baseball-live-kr/backend-release.env}"

if [[ -f "${CONFIG_FILE}" ]]; then
  set -a
  source "${CONFIG_FILE}"
  set +a
fi

GITHUB_REPOSITORY="${GITHUB_REPOSITORY:-}"
GITHUB_TOKEN="${GITHUB_TOKEN:-}"
GITHUB_API_VERSION="${GITHUB_API_VERSION:-2026-03-10}"
RELEASE_ASSET_NAME="${RELEASE_ASSET_NAME:-baseball-live-kr-backend-server.tar.gz}"
INSTALL_ROOT="${INSTALL_ROOT:-$HOME/baseball-live-kr-backend}"
SERVICE_NAME="${SERVICE_NAME:-baseball-live-kr-backend}"
PORT="${PORT:-17361}"
HEALTH_URL="${HEALTH_URL:-http://127.0.0.1:${PORT}/v1/health}"
INSTALL_RELEASE_COMMAND="${INSTALL_RELEASE_COMMAND:-$HOME/.local/bin/baseball-live-kr-backend-install-release}"

if [[ -z "${GITHUB_REPOSITORY}" ]]; then
  echo "GITHUB_REPOSITORY is required in ${CONFIG_FILE}." >&2
  exit 1
fi

for command_name in curl jq "${INSTALL_RELEASE_COMMAND}"; do
  if ! command -v "${command_name}" >/dev/null 2>&1; then
    echo "${command_name} is required on the remote backend server." >&2
    exit 1
  fi
done

github_json_curl_args=(
  -fsSL
  -H "Accept: application/vnd.github+json"
  -H "X-GitHub-Api-Version: ${GITHUB_API_VERSION}"
)
github_asset_curl_args=(
  -fsSL
  -H "Accept: application/octet-stream"
  -H "X-GitHub-Api-Version: ${GITHUB_API_VERSION}"
)

if [[ -n "${GITHUB_TOKEN}" ]]; then
  github_json_curl_args+=(-H "Authorization: Bearer ${GITHUB_TOKEN}")
  github_asset_curl_args+=(-H "Authorization: Bearer ${GITHUB_TOKEN}")
fi

release_api_url="https://api.github.com/repos/${GITHUB_REPOSITORY}/releases/latest"
release_json="$(curl "${github_json_curl_args[@]}" "${release_api_url}")"
tag_name="$(jq -r '.tag_name // empty' <<<"${release_json}")"
asset_api_url="$(jq -r --arg name "${RELEASE_ASSET_NAME}" '.assets[]? | select(.name == $name) | .url' <<<"${release_json}" | head -n 1)"

if [[ -z "${tag_name}" ]]; then
  echo "Latest GitHub release did not include tag_name." >&2
  exit 1
fi

if [[ -z "${asset_api_url}" ]]; then
  echo "Release ${tag_name} does not include ${RELEASE_ASSET_NAME}." >&2
  exit 1
fi

current_tag_file="${INSTALL_ROOT}/.release-tag"
current_dir="${INSTALL_ROOT}/current"

if [[ -d "${current_dir}" && -f "${current_tag_file}" && "$(cat "${current_tag_file}")" == "${tag_name}" ]]; then
  echo "Backend release ${tag_name} is already deployed."
  exit 0
fi

asset_updated_at="$(jq -r --arg name "${RELEASE_ASSET_NAME}" '[.assets[]? | select(.name == $name) | .updated_at] | first // empty' <<<"${release_json}")"
failed_release_file="${INSTALL_ROOT}/.failed-release"
release_id="${tag_name} ${asset_updated_at}"

if [[ -f "${failed_release_file}" && "$(cat "${failed_release_file}")" == "${release_id}" ]]; then
  echo "Backend release ${tag_name} failed before. Waiting for a new release, or remove ${failed_release_file} to retry."
  exit 0
fi

download_dir="$(mktemp -d)"
download_path="${download_dir}/${RELEASE_ASSET_NAME}"

cleanup() {
  rm -rf "${download_dir}"
}
trap cleanup EXIT

curl "${github_asset_curl_args[@]}" \
  -o "${download_path}" \
  "${asset_api_url}"

export INSTALL_ROOT SERVICE_NAME PORT HEALTH_URL
install_status=0
"${INSTALL_RELEASE_COMMAND}" "${download_path}" "${tag_name}" || install_status=$?

case "${install_status}" in
  0)
    printf '%s\n' "${tag_name}" > "${current_tag_file}"
    rm -f "${failed_release_file}"
    ;;
  2)
    printf '%s\n' "${release_id}" > "${failed_release_file}"
    ;;
esac
exit "${install_status}"
