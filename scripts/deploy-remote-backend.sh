#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

DEPLOY_ENV="${DEPLOY_ENV:-production}"
case "${DEPLOY_ENV}" in
  production|staging) ;;
  *)
    echo "DEPLOY_ENV must be 'production' or 'staging' (got '${DEPLOY_ENV}')." >&2
    exit 1
    ;;
esac

if [[ "${DEPLOY_ENV}" == "staging" ]]; then
  LOCAL_SECRET_FILE="${LOCAL_SECRET_FILE:-$ROOT_DIR/.connect/backend-deploy-staging.env}"
else
  LOCAL_SECRET_FILE="${LOCAL_SECRET_FILE:-$ROOT_DIR/.connect/backend-deploy.env}"
fi

if [[ -f "${LOCAL_SECRET_FILE}" ]]; then
  set -a
  # shellcheck disable=SC1090
  source "${LOCAL_SECRET_FILE}"
  set +a
elif [[ "${DEPLOY_ENV}" == "staging" && "${DRY_RUN:-0}" == "1" ]]; then
  echo "DRY_RUN: ${LOCAL_SECRET_FILE} not found; continuing with environment values only." >&2
elif [[ "${DEPLOY_ENV}" == "staging" ]]; then
  echo "Staging deploy config not found: ${LOCAL_SECRET_FILE}" >&2
  echo "Create it with the staging values (keep real values out of tracked files):" >&2
  echo "  SSH_TARGET=user@staging-host" >&2
  echo "  # optional overrides: SSH_PORT, REMOTE_DIR, SERVICE_NAME, PORT, HOST, HEALTH_URL" >&2
  exit 1
fi

BACKEND_DIR="${ROOT_DIR}/backend-spike"
OUT_DIR="${OUT_DIR:-$ROOT_DIR/.build/transfer}"
ARCHIVE_PATH="${ARCHIVE_PATH:-$OUT_DIR/baseball-live-kr-backend-server.tar.gz}"
SSH_TARGET="${SSH_TARGET:-}"
SSH_PORT="${SSH_PORT:-22}"
NODE_ENV="${NODE_ENV:-production}"
if [[ "${DEPLOY_ENV}" == "staging" ]]; then
  REMOTE_DIR="${REMOTE_DIR:-/home/suhohan/baseball-live-kr-backend-staging}"
  SERVICE_NAME="${SERVICE_NAME:-baseball-live-kr-backend-staging}"
  PORT="${PORT:-17362}"
  HOST="${HOST:-0.0.0.0}"
else
  REMOTE_DIR="${REMOTE_DIR:-/home/suhohan/baseball-live-kr-backend}"
  SERVICE_NAME="${SERVICE_NAME:-baseball-live-kr-backend}"
  PORT="${PORT:-17361}"
  # nginx on the same server is the only way in.
  HOST="${HOST:-127.0.0.1}"
fi
HEALTH_URL="${HEALTH_URL:-http://127.0.0.1:${PORT}/v1/health}"
DRY_RUN="${DRY_RUN:-0}"

if [[ -z "${SSH_TARGET}" ]]; then
  echo "SSH_TARGET is required. Set it in the environment or ${LOCAL_SECRET_FILE}." >&2
  exit 1
fi

run() {
  if [[ "${DRY_RUN}" == "1" ]]; then
    printf '+'
    printf ' %q' "$@"
    printf '\n'
    return 0
  fi

  "$@"
}

remote_sh() {
  local script="$1"

  if [[ "${DRY_RUN}" == "1" ]]; then
    printf '+ ssh -p %q %q %q\n' "${SSH_PORT}" "${SSH_TARGET}" "${script}"
    return 0
  fi

  ssh -p "${SSH_PORT}" "${SSH_TARGET}" "${script}"
}

OUT_DIR="${OUT_DIR}" ARCHIVE_PATH="${ARCHIVE_PATH}" "${ROOT_DIR}/scripts/package-backend-server.sh"

printf 'Deploying backend archive %s to %s:%s (env: %s)\n' "${ARCHIVE_PATH}" "${SSH_TARGET}" "${REMOTE_DIR}" "${DEPLOY_ENV}"

RELEASE_NAME="manual-$(date +%Y%m%d%H%M%S)"
REMOTE_ARCHIVE="${REMOTE_DIR}/${RELEASE_NAME}.tar.gz"

remote_sh "mkdir -p '${REMOTE_DIR}' ~/.local/bin ~/.config/baseball-live-kr ~/.config/systemd/user"
run scp -P "${SSH_PORT}" "${ARCHIVE_PATH}" "${SSH_TARGET}:${REMOTE_ARCHIVE}"
run scp -P "${SSH_PORT}" "${ROOT_DIR}/scripts/backend-install-release.sh" "${SSH_TARGET}:.local/bin/baseball-live-kr-backend-install-release"

# The release updater uses the same layout and service file, so either one can deploy next.
remote_sh "cat > ~/.config/systemd/user/${SERVICE_NAME}.service <<'SERVICE'
[Unit]
Description=Baseball LIVE KR backend
After=network-online.target
Wants=network-online.target

[Service]
Type=simple
WorkingDirectory=${REMOTE_DIR}/current
Environment=NODE_ENV=${NODE_ENV}
Environment=HOST=${HOST}
Environment=PORT=${PORT}
EnvironmentFile=-%h/.config/baseball-live-kr/${SERVICE_NAME}.env
ExecStart=${REMOTE_DIR}/current/run-backend.command
Restart=always
RestartSec=3

[Install]
WantedBy=default.target
SERVICE
systemctl --user daemon-reload
systemctl --user enable '${SERVICE_NAME}.service'"

printf 'Installing backend release and checking health: %s\n' "${HEALTH_URL}"
remote_sh "chmod 755 ~/.local/bin/baseball-live-kr-backend-install-release && install_status=0; INSTALL_ROOT='${REMOTE_DIR}' SERVICE_NAME='${SERVICE_NAME}' PORT='${PORT}' HEALTH_URL='${HEALTH_URL}' ~/.local/bin/baseball-live-kr-backend-install-release '${REMOTE_ARCHIVE}' '${RELEASE_NAME}' || install_status=\$?; rm -f '${REMOTE_ARCHIVE}'; exit \$install_status"

cat <<EOF

Remote backend deployed (env: ${DEPLOY_ENV}).

Service:
  systemctl --user status ${SERVICE_NAME}.service

Logs:
  journalctl --user -u ${SERVICE_NAME}.service -f

Health:
  ${HEALTH_URL}
EOF
