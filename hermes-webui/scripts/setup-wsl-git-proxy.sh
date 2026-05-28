#!/usr/bin/env bash
# Configure git/curl in WSL to use the Windows host proxy (Clash/V2Ray on 7890).
set -eu

HOST_IP="$(grep -m1 nameserver /etc/resolv.conf | awk '{print $2}')"
PROXY="http://${HOST_IP}:7890"

echo "Windows host IP: ${HOST_IP}"
echo "Proxy: ${PROXY}"

if ! curl -s -o /dev/null --max-time 10 -x "${PROXY}" https://github.com; then
  echo "[warn] Proxy probe failed — is the proxy running on Windows 127.0.0.1:7890?" >&2
  exit 1
fi

git config --global http.proxy "${PROXY}"
git config --global https.proxy "${PROXY}"
echo "[ok] git proxy configured globally in WSL"

for repo in /mnt/d/ai/hermes/hermes-webui /mnt/d/ai/hermes/hermes-agent; do
  if [ -d "${repo}/.git" ]; then
    echo "[test] ${repo}"
    git -C "${repo}" ls-remote --heads origin 2>&1 | head -1
  fi
done

echo "[ok] GitHub reachable from WSL via proxy"
