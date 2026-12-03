#!/usr/bin/env bash
set -euo pipefail
image=$1
version=$2
name="siyuan-smoke-$GITHUB_RUN_ID"
trap 'docker rm -fv "$name" >/dev/null 2>&1 || true' EXIT
# Match Compose: the upstream entrypoint requires a mounted workspace.
# The test container is disposable and bound to loopback only.
docker run -d --name "$name" -p 127.0.0.1::6806 \
  -v /siyuan/workspace \
  -e SIYUAN_ACCESS_AUTH_CODE_BYPASS=true "$image" >/dev/null
port=$(docker port "$name" 6806/tcp | cut -d: -f2)
base="http://127.0.0.1:$port"
for ((i=0; i<90; i++)); do
  if curl -fsS --max-time 3 "$base/api/system/version" 2>/dev/null | \
    jq -e --arg version "${version#v}" '.code == 0 and .data == $version' >/dev/null; then
    curl -fsS --max-time 15 "$base/mcp" -H 'Content-Type: application/json' \
      -H 'Accept: application/json, text/event-stream' -H 'MCP-Protocol-Version: 2025-03-26' \
      --data '{"jsonrpc":"2.0","id":1,"method":"initialize","params":{"protocolVersion":"2025-03-26","capabilities":{},"clientInfo":{"name":"release-smoke","version":"1"}}}' | \
      python3 -c 'import json,sys; body=sys.stdin.read(); lines=[line[6:] for line in body.splitlines() if line.startswith("data: ")]; data=json.loads(lines[0] if lines else body); assert data["id"] == 1 and data["result"]["protocolVersion"] and data["result"]["serverInfo"]["name"]'
    exit 0
  fi
  sleep 2
done
docker logs "$name" >&2
exit 1
