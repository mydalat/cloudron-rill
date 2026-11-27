#!/bin/bash
# sync.sh: fetch the Rill project from git into /app/data/repo.
# Called by start.sh on boot and by the Cloudron scheduler every few minutes. Rill watches the project
# directory, so a pulled change is picked up without a restart. Ignored files (tmp/, .env) survive the reset.
set -euo pipefail

DATA=/app/data
export HOME="${DATA}/home"
REPO="${DATA}/repo"
KEY="${DATA}/.ssh/deploy_key"

if [[ -f "${DATA}/env.sh" ]]; then
  # shellcheck source=/dev/null
  source "${DATA}/env.sh"
fi
if [[ -z "${RILL_GIT_URL:-}" ]]; then
  exit 0
fi
BRANCH="${RILL_GIT_BRANCH:-main}"

as_app() { gosu cloudron:cloudron env HOME="${HOME}" GIT_SSH_COMMAND="${GIT_SSH_COMMAND}" "$@"; }

mkdir -p "${DATA}/.ssh"
chown cloudron:cloudron "${DATA}/.ssh"
chmod 0700 "${DATA}/.ssh"
if [[ ! -f "${KEY}" ]]; then
  gosu cloudron:cloudron ssh-keygen -q -t ed25519 -N '' -C "cloudron-rill@${CLOUDRON_APP_DOMAIN:-local}" -f "${KEY}"
fi
export GIT_SSH_COMMAND="ssh -i ${KEY} -o IdentitiesOnly=yes -o StrictHostKeyChecking=accept-new -o UserKnownHostsFile=${DATA}/.ssh/known_hosts"

if [[ ! -d "${REPO}/.git" ]]; then
  rm -rf "${REPO}"
  if ! as_app git clone --quiet --depth 1 --branch "${BRANCH}" "${RILL_GIT_URL}" "${REPO}"; then
    echo "==> sync: clone of ${RILL_GIT_URL} failed. Add this read-only deploy key to the repository:"
    echo "==> sync: deploy key: $(cat "${KEY}.pub")"
    exit 1
  fi
  echo "==> sync: cloned ${RILL_GIT_URL} (${BRANCH}) at $(as_app git -C "${REPO}" rev-parse --short HEAD)"
else
  before=$(as_app git -C "${REPO}" rev-parse --short HEAD)
  if ! as_app git -C "${REPO}" fetch --quiet --depth 1 origin "${BRANCH}"; then
    echo "==> sync: fetch failed, keeping ${before}"
    exit 1
  fi
  as_app git -C "${REPO}" reset --quiet --hard FETCH_HEAD
  after=$(as_app git -C "${REPO}" rev-parse --short HEAD)
  if [[ "${before}" != "${after}" ]]; then
    echo "==> sync: ${before} -> ${after}"
  fi
fi

# Connector credentials live outside git: copy /app/data/rill.env to the project's .env.
PROJECT="${REPO}/${RILL_GIT_SUBDIR:-.}"
if [[ -f "${DATA}/rill.env" && -d "${PROJECT}" ]]; then
  install -o cloudron -g cloudron -m 0600 "${DATA}/rill.env" "${PROJECT}/.env"
fi
exit 0
