#!/usr/bin/env bash
set -eu
echo "resolv:"
cat /etc/resolv.conf
echo "route:"
ip route | head -3
DEFAULT_IP="$(ip route show default | awk '{print $3}')"
RESOLV_IP="$(grep -m1 nameserver /etc/resolv.conf | awk '{print $2}')"
for ip in "$DEFAULT_IP" "$RESOLV_IP" "127.0.0.1"; do
  echo "testing proxy via $ip:7890"
  curl -s -o /dev/null -w "  http_code=%{http_code} time=%{time_total}s\n" --max-time 8 -x "http://${ip}:7890" https://github.com || echo "  failed"
done
