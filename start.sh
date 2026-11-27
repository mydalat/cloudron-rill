#!/bin/bash
# Entrypoint. Runs as root for setup, then starts supervisor (nginx + Rill, see supervisord.conf).
# Writable state lives only in /app/data (Cloudron backs it up); the rest of the filesystem is read-only.
set -euo pipefail

DATA=/app/data
export HOME="${DATA}/home"          # ~/.rill (CLI config) and ~/.duckdb (DuckDB extensions) must be writable;
                                    # gosu resets HOME to the user's read-only home, so it is passed again with env
LOCAL_PROJECT="${DATA}/project"

mkdir -p "${HOME}/.rill" "${LOCAL_PROJECT}"

# Operator settings, created once and never overwritten.
if [[ ! -f "${DATA}/env.sh" ]]; then
  cp /app/pkg/env.sh.template "${DATA}/env.sh"
fi
# shellcheck source=/dev/null
source "${DATA}/env.sh"

# No usage analytics from a server install.
if ! grep -qs '^analytics_enabled:' "${HOME}/.rill/config.yaml"; then
  echo 'analytics_enabled: false' >> "${HOME}/.rill/config.yaml"
fi

# Cloudron does not preserve ownership across restarts or restores: assert it on every boot.
chown -R cloudron:cloudron "${DATA}"

# Project source: the git repository when RILL_GIT_URL is set and reachable, otherwise the local project.
PROJECT="${LOCAL_PROJECT}"
if [[ -n "${RILL_GIT_URL:-}" ]]; then
  if /app/pkg/sync.sh && [[ -f "${DATA}/repo/${RILL_GIT_SUBDIR:-.}/rill.yaml" ]]; then
    PROJECT="${DATA}/repo/${RILL_GIT_SUBDIR:-.}"
  else
    echo "==> git project not available yet, serving the local project; restart the app after fixing access"
  fi
fi

# Local project on first boot: an empty DuckDB project, so the app is healthy before any dashboards exist.
if [[ "${PROJECT}" == "${LOCAL_PROJECT}" && ! -f "${PROJECT}/rill.yaml" ]]; then
  echo "==> first boot: creating an empty Rill project in ${PROJECT}"
  (cd "${PROJECT}" && gosu cloudron:cloudron env HOME="${HOME}" /app/code/rill init . --olap duckdb --agent none --interactive=false)
fi

# Hand over to supervisor: nginx (port 9009, strips the Authorization header) in front of Rill (port 9010).
echo "${PROJECT}" > /run/rill-project
mkdir -p /run/nginx/body /run/nginx/proxy /run/nginx/fastcgi /run/nginx/uwsgi /run/nginx/scgi
chown -R cloudron:cloudron /run/nginx
exec /usr/bin/supervisord --configuration /app/pkg/supervisord.conf
