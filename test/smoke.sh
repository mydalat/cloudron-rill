#!/bin/bash
# smoke.sh: run the image the way Cloudron does and check it.
#   test/smoke.sh <image>
# Read-only root filesystem, tmpfs /run and /tmp, /app/data as a volume, the Cloudron origin variable.
# Checks: /v1/ping 200 from outside the container (Rill must not bind only to localhost), UI 200,
# MCP initialize answers, no executable-stack DuckDB libraries, a restart keeps the project and env.sh.
set -euo pipefail
IMAGE="${1:?usage: test/smoke.sh <image>}"
NAME=rill-smoke
DATA="$(mktemp -d)"
PORT=19009
cleanup() { docker rm -f "${NAME}" >/dev/null 2>&1 || true; sudo rm -rf "${DATA}" 2>/dev/null || rm -rf "${DATA}" || true; }
trap cleanup EXIT

run() {
  docker run -d --name "${NAME}" --read-only \
    --tmpfs /run:rw,exec,mode=755 --tmpfs /tmp:rw,exec,mode=1777 \
    -v "${DATA}":/app/data \
    -e CLOUDRON_APP_ORIGIN=https://report.example.com -e CLOUDRON_APP_DOMAIN=report.example.com \
    -p 127.0.0.1:${PORT}:9009 "${IMAGE}" >/dev/null
}
wait_ready() {
  for i in $(seq 1 90); do
    if [[ "$(curl -s -o /dev/null -w '%{http_code}' "http://127.0.0.1:${PORT}/v1/ping")" == 200 ]]; then
      echo "ready after ${i}s"; return 0
    fi
    if ! docker ps -q -f name="^${NAME}$" | grep -q .; then echo "container exited"; docker logs "${NAME}" | tail -50; return 1; fi
    sleep 1
  done
  echo "not ready after 90s"; docker logs "${NAME}" | tail -80; return 1
}

echo "== first boot"
run
wait_ready
code=$(curl -s -o /dev/null -w '%{http_code}' "http://127.0.0.1:${PORT}/")
echo "UI /: ${code}"; [[ "${code}" == 200 ]]

mcp=$(curl -s -o /dev/null -w '%{http_code}' -X POST "http://127.0.0.1:${PORT}/mcp" \
  -H 'Content-Type: application/json' -H 'Accept: application/json, text/event-stream' \
  -d '{"jsonrpc":"2.0","id":1,"method":"initialize","params":{"protocolVersion":"2025-06-18","capabilities":{},"clientInfo":{"name":"smoke","version":"0"}}}')
echo "MCP initialize: ${mcp}"; [[ "${mcp}" == 200 ]]

echo "== project files"
docker exec "${NAME}" ls -la /app/data/project
docker exec "${NAME}" test -f /app/data/project/rill.yaml

echo "== executable-stack check on DuckDB libraries"
bad=$(sudo find "${DATA}/home" -type f \( -name '*.so*' -o -name '*.duckdb_extension' \) -exec sh -c 'readelf -lW "$1" 2>/dev/null | grep -q "GNU_STACK.*RWE" && echo "$1"' _ {} \; || true)
count=$(sudo find "${DATA}/home" -type f -name '*.duckdb_extension' | wc -l)
echo "duckdb extensions found: ${count}"
if [[ -n "${bad}" ]]; then echo "execstack libraries:"; echo "${bad}"; exit 1; fi

echo "== memory at rest"
docker stats --no-stream --format '{{.Name}} {{.MemUsage}} {{.CPUPerc}}' "${NAME}"

echo "== logs (errors only)"
docker logs "${NAME}" 2>&1 | grep -iE '"level":"(error|fatal)"|read-only file system|permission denied' || echo "no errors"

echo "== restart keeps state"
sum_before=$(sudo sha256sum "${DATA}/project/rill.yaml" "${DATA}/env.sh")
docker restart "${NAME}" >/dev/null
wait_ready
sum_after=$(sudo sha256sum "${DATA}/project/rill.yaml" "${DATA}/env.sh")
[[ "${sum_before}" == "${sum_after}" ]] && echo "state kept"

echo "SMOKE OK"
