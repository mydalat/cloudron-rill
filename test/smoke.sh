#!/bin/bash
# smoke.sh: run the image the way Cloudron does and check it.
#   test/smoke.sh <image>
# Read-only root filesystem, tmpfs /run and /tmp, /app/data as a volume, the Cloudron origin variable.
# Scenario 1, local project: /v1/ping 200 from outside the container (Rill must not bind only to localhost), UI 200,
#   MCP initialize answers, no executable-stack DuckDB libraries, a restart keeps the project and env.sh.
# Scenario 2, git project: clone from a fixture repository, serve its subdirectory, pull a new commit with sync.sh.
# Scenario 3, unreachable private repository: the app stays healthy on the local project and logs its deploy key.
set -euo pipefail
IMAGE="${1:?usage: test/smoke.sh <image>}"
NAME=rill-smoke
PORT=19009
WORK="$(mktemp -d)"
cleanup() { docker rm -f "${NAME}" >/dev/null 2>&1 || true; sudo rm -rf "${WORK}" 2>/dev/null || true; }
trap cleanup EXIT

run() {  # run <data dir> [extra docker args...]
  local data="$1"; shift
  docker rm -f "${NAME}" >/dev/null 2>&1 || true
  docker run -d --name "${NAME}" --read-only \
    --tmpfs /run:rw,exec,mode=755 --tmpfs /tmp:rw,exec,mode=1777 \
    -v "${data}":/app/data "$@" \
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
no_errors() {
  docker logs "${NAME}" 2>&1 | grep -iE '"level":"(error|fatal)"|read-only file system|permission denied' && return 1 || echo "no errors"
}

echo "=== scenario 1: local project"
D1="${WORK}/data1"; mkdir -p "${D1}"
run "${D1}"
wait_ready
code=$(curl -s -o /dev/null -w '%{http_code}' "http://127.0.0.1:${PORT}/")
echo "UI /: ${code}"; [[ "${code}" == 200 ]]
mcp=$(curl -s -o /dev/null -w '%{http_code}' -X POST "http://127.0.0.1:${PORT}/mcp" \
  -H 'Content-Type: application/json' -H 'Accept: application/json, text/event-stream' \
  -d '{"jsonrpc":"2.0","id":1,"method":"initialize","params":{"protocolVersion":"2025-06-18","capabilities":{},"clientInfo":{"name":"smoke","version":"0"}}}')
echo "MCP initialize: ${mcp}"; [[ "${mcp}" == 200 ]]
# Cloudron forwards the client's Authorization header after proxyAuth checked it; the app must still answer.
basic=$(curl -s -o /dev/null -w '%{http_code}' -u 'svc:secret' "http://127.0.0.1:${PORT}/v1/ping")
echo "ping with Basic header: ${basic}"; [[ "${basic}" == 200 ]]
mcpb=$(curl -s -o /dev/null -w '%{http_code}' -u 'svc:secret' -X POST "http://127.0.0.1:${PORT}/mcp" \
  -H 'Content-Type: application/json' -H 'Accept: application/json, text/event-stream' \
  -d '{"jsonrpc":"2.0","id":1,"method":"initialize","params":{"protocolVersion":"2025-06-18","capabilities":{},"clientInfo":{"name":"smoke","version":"0"}}}')
echo "MCP initialize with Basic header: ${mcpb}"; [[ "${mcpb}" == 200 ]]
# Behind Cloudron the request carries the app's real Host name, not a loopback address.
mcph=$(curl -s -o /dev/null -w '%{http_code}' -H 'Host: report.example.com' -X POST "http://127.0.0.1:${PORT}/mcp" \
  -H 'Content-Type: application/json' -H 'Accept: application/json, text/event-stream' \
  -d '{"jsonrpc":"2.0","id":1,"method":"initialize","params":{"protocolVersion":"2025-06-18","capabilities":{},"clientInfo":{"name":"smoke","version":"0"}}}')
echo "MCP initialize with the app Host name: ${mcph}"; [[ "${mcph}" == 200 ]]
uih=$(curl -s -o /dev/null -w '%{http_code}' -H 'Host: report.example.com' "http://127.0.0.1:${PORT}/")
echo "UI with the app Host name: ${uih}"; [[ "${uih}" == 200 ]]
docker exec "${NAME}" test -f /app/data/project/rill.yaml
bad=$(sudo find "${D1}/home" -type f \( -name '*.so*' -o -name '*.duckdb_extension' \) -exec sh -c 'readelf -lW "$1" 2>/dev/null | grep -q "GNU_STACK.*RWE" && echo "$1"' _ {} \; || true)
echo "duckdb extensions: $(sudo find "${D1}/home" -type f -name '*.duckdb_extension' | wc -l)"
if [[ -n "${bad}" ]]; then echo "execstack libraries:"; echo "${bad}"; exit 1; fi
docker stats --no-stream --format 'memory at rest: {{.MemUsage}}' "${NAME}"
no_errors
sum_before=$(sudo sha256sum "${D1}/project/rill.yaml" "${D1}/env.sh")
docker restart "${NAME}" >/dev/null
wait_ready
[[ "${sum_before}" == "$(sudo sha256sum "${D1}/project/rill.yaml" "${D1}/env.sh")" ]] && echo "restart keeps state"

echo "=== scenario 2: project from git"
FIX="${WORK}/fixture"; SRC="${WORK}/src"; D2="${WORK}/data2"
mkdir -p "${FIX}" "${SRC}/rill/connectors" "${D2}"
git init -q --bare -b main "${FIX}/data.git"
printf 'compiler: rillv1\nolap_connector: duckdb\n' > "${SRC}/rill/rill.yaml"
printf 'type: connector\ndriver: duckdb\nmanaged: true\n' > "${SRC}/rill/connectors/duckdb.yaml"
git -C "${SRC}" init -q -b main
git -C "${SRC}" -c user.name=smoke -c user.email=smoke@example.com add -A
git -C "${SRC}" -c user.name=smoke -c user.email=smoke@example.com commit -q -m one
git -C "${SRC}" push -q "${FIX}/data.git" main
sudo chown -R 1000:1000 "${FIX}"
printf 'RILL_GIT_URL=file:///fixture/data.git\nRILL_GIT_BRANCH=main\nRILL_GIT_SUBDIR=rill\n' > "${D2}/env.sh"
run "${D2}" -v "${FIX}":/fixture
wait_ready
docker logs "${NAME}" 2>&1 | grep -F 'with project /app/data/repo/rill'
echo "second commit" > "${SRC}/rill/README.md"
git -C "${SRC}" -c user.name=smoke -c user.email=smoke@example.com add -A
git -C "${SRC}" -c user.name=smoke -c user.email=smoke@example.com commit -q -m two
sudo chown -R "$(id -u):$(id -g)" "${FIX}"; git -C "${SRC}" push -q "${FIX}/data.git" main; sudo chown -R 1000:1000 "${FIX}"
docker exec "${NAME}" /app/pkg/sync.sh
docker exec "${NAME}" test -f /app/data/repo/rill/README.md && echo "sync pulled the new commit"
test -f "${D2}/.ssh/deploy_key.pub" && echo "deploy key created"
no_errors

echo "=== scenario 3: private repository without access"
D3="${WORK}/data3"; mkdir -p "${D3}"
printf 'RILL_GIT_URL=git@github.com:mydalat/data.git\nRILL_GIT_BRANCH=main\nRILL_GIT_SUBDIR=rill\n' > "${D3}/env.sh"
run "${D3}"
wait_ready
docker logs "${NAME}" 2>&1 | grep -F 'deploy key: ssh-ed25519'
docker logs "${NAME}" 2>&1 | grep -F 'with project /app/data/project'

echo "SMOKE OK"
