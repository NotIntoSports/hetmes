# Hermes scripts (internal)

End users only need **`Hermes.bat`** at repo root.

## windows/

| Script | Purpose |
|--------|---------|
| `launch.ps1` | Start WebUI + Agent (called by Hermes.bat) |
| `hermes-common.ps1` | Shared helpers |
| `admin.ps1` | Status / stop / restart / offline bundle |
| `create-desktop-shortcut.ps1` | Desktop shortcut helper |
| `pack-client.ps1` | Build distribution zip |

```powershell
powershell -File scripts\windows\admin.ps1 -Action Status
powershell -File scripts\windows\admin.ps1 -Action PrepareOffline
powershell -File scripts\windows\pack-client.ps1
```

## offline/

| Script | Purpose |
|--------|---------|
| `prepare-offline.ps1` | Download wheels into `bundle/offline/wheels` |
