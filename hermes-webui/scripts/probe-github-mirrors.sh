#!/usr/bin/env bash
set -eu
for url in \
  "https://github.com" \
  "https://ghfast.top/https://github.com" \
  "https://mirror.ghproxy.com/https://github.com" \
  "https://gitclone.com/github.com"
do
  echo "testing ${url}"
  curl -s -o /dev/null -w "  http_code=%{http_code} time=%{time_total}s\n" --max-time 12 "${url}/nesquena/hermes-webui" || echo "  failed"
done
