#!/bin/bash
# Started by supervisor. Rill listens on 9010 inside the container; nginx on 9009 is the app's httpPort.
set -euo pipefail

DATA=/app/data
export HOME="${DATA}/home"
if [[ -f "${DATA}/env.sh" ]]; then
  # shellcheck source=/dev/null
  source "${DATA}/env.sh"
fi
PROJECT="$(cat /run/rill-project)"

args=(start "${PROJECT}"
  --no-open
  --pull-env=false
  --environment "${RILL_ENVIRONMENT:-prod}"
  --port 9010
  --log-format json)
if [[ "${RILL_PREVIEW:-false}" == "true" ]]; then
  args+=(--preview)
fi
if [[ -n "${CLOUDRON_APP_ORIGIN:-}" ]]; then
  args+=(--allowed-origins "${CLOUDRON_APP_ORIGIN}")
fi

echo "==> starting Rill ${RILL_VERSION:-unknown} with project ${PROJECT}"
exec gosu cloudron:cloudron env HOME="${HOME}" /app/code/rill "${args[@]}"
