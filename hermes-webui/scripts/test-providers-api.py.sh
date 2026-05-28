#!/usr/bin/env bash
set -eu
cd /mnt/d/ai/hermes/hermes-webui
timeout 90 .venv/bin/python - <<'PY'
import time
t = time.time()
from api.providers import get_providers
r = get_providers()
print('ok', len(r.get('providers', [])), 'providers in', round(time.time()-t, 2), 's')
PY
