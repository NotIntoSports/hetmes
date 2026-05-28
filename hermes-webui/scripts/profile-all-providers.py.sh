#!/usr/bin/env bash
set -eu
cd /mnt/d/ai/hermes/hermes-webui
.venv/bin/python - <<'PY'
import time, re
from api.providers import (
    _PROVIDER_DISPLAY, _PROVIDER_MODELS, _OAUTH_PROVIDERS, _PROVIDER_ENV_VAR,
    _provider_is_oauth, _provider_has_key, get_config,
)
from api.config import _read_live_provider_model_ids

cfg = get_config()
providers_cfg = cfg.get('providers', {})
known_ids = set(_PROVIDER_DISPLAY.keys()) | set(_PROVIDER_MODELS.keys())
if isinstance(providers_cfg, dict):
    known_ids.update(providers_cfg.keys())
known_ids.update(_OAUTH_PROVIDERS)

total = 0
for pid in sorted(known_ids):
    t0 = time.time()
    is_oauth = _provider_is_oauth(pid)
    has_key = _provider_has_key(pid)
    if is_oauth:
        from hermes_cli.auth import get_auth_status as _gas
        _gas(pid)
    elif not has_key and pid not in _PROVIDER_ENV_VAR:
        if re.match(r'^[a-z][a-z0-9_-]{0,63}$', pid):
            from hermes_cli.auth import get_auth_status as _gas
            _gas(pid)
    if pid == 'openai-codex':
        _read_live_provider_model_ids('openai-codex')
    if pid == 'xai-oauth':
        _read_live_provider_model_ids('xai-oauth')
    if pid == 'nous':
        from hermes_cli.models import provider_model_ids as _pmi
        _pmi('nous')
    if pid == 'lmstudio':
        from hermes_cli.models import provider_model_ids as _pmi
        _pmi('lmstudio')
    dt = time.time() - t0
    total += dt
    if dt > 0.3:
        print(f'{pid}: {dt:.2f}s')
print('TOTAL', round(total, 2))
PY
