#!/usr/bin/env bash
set -eu
cd /mnt/d/ai/hermes/hermes-webui
.venv/bin/python - <<'PY'
import time
import traceback

# Patch to time each provider auth/model probe
from api import providers as pmod

orig = pmod.get_providers

def timed_get_providers():
    from api.providers import (
        _PROVIDER_DISPLAY, _PROVIDER_MODELS, _OAUTH_PROVIDERS,
        _provider_is_oauth, _provider_has_key, get_config,
    )
    from api.config import _read_live_provider_model_ids

    cfg = get_config()
    providers_cfg = cfg.get("providers", {})
    known_ids = set(pmod._PROVIDER_DISPLAY.keys()) | set(pmod._PROVIDER_MODELS.keys())
    if isinstance(providers_cfg, dict):
        known_ids.update(providers_cfg.keys())
    known_ids.update(pmod._OAUTH_PROVIDERS)

    slow = []
    for pid in sorted(known_ids):
        t0 = time.time()
        try:
            if pmod._provider_is_oauth(pid):
                from hermes_cli.auth import get_auth_status as _gas
                _gas(pid)
            if pid in ("openai-codex", "xai-oauth", "nous", "lmstudio"):
                from api.config import _read_live_provider_model_ids
                _read_live_provider_model_ids(pid if pid != "nous" else pid)
                if pid == "nous":
                    from hermes_cli.models import provider_model_ids as _pmi
                    _pmi("nous")
                if pid == "lmstudio":
                    from hermes_cli.models import provider_model_ids as _pmi
                    _pmi("lmstudio")
        except Exception as e:
            pass
        dt = time.time() - t0
        if dt > 0.5:
            slow.append((pid, round(dt, 2)))
            print(f"SLOW {pid}: {dt:.2f}s", flush=True)

    print("slow providers:", slow, flush=True)

timed_get_providers()
print("calling full get_providers with 120s cap...", flush=True)
t0 = time.time()
try:
    import signal
    def _alarm(*a):
        raise TimeoutError('get_providers hung')
    signal.signal(signal.SIGALRM, _alarm)
    signal.alarm(120)
    r = orig()
    signal.alarm(0)
    print('done', len(r.get('providers', [])), round(time.time()-t0, 2), 's')
except Exception as e:
    print('FAILED', e, round(time.time()-t0, 2), 's')
PY
