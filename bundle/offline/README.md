# Offline dependency bundle

This folder holds a **pre-built offline install kit** for Hermes (WSL/Linux).

## Prepare once (needs network)

On a machine with WSL2 and internet, from the repo root:

```powershell
powershell -File scripts\windows\admin.ps1 -Action PrepareOffline
```

Or inside WSL:

```bash
bash scripts/offline/prepare-bundle.sh
```

This creates:

| Path | Purpose |
|------|---------|
| `wheels/` | Pip wheels for agent + webui |
| `debs/` | Optional Ubuntu `.deb` packages for python3/venv (offline apt) |
| `.ready` | Marker: recipients can install without PyPI |
| `MANIFEST.json` | Python / distro versions used when bundling |

## Recipient (no PyPI)

If `.ready` exists, the installer sets `HERMES_OFFLINE=1` and installs only from `wheels/`.

You still need:

- **WSL2 + Ubuntu** (one-time; run `安装 Hermes.bat` as Administrator with network once)
- **Optional one-time apt** if `debs/` is empty and base image lacks `python3-venv`

LLM API calls still need network when chatting; offline here means **no pip/apt during startup**.

## Size

The bundle is large (often 500MB–2GB). Zip the whole `hermes` folder including `bundle/offline/wheels` when sharing.
