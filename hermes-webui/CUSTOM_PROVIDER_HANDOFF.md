# Custom Cloud Provider WebUI Handoff

## User Request

User wants Hermes WebUI to support adding custom cloud-vendor AI models/providers from the frontend UI.

Important clarification: Hermes Agent is still the backend runtime that sends model requests. The change so far is in `hermes-webui`, because WebUI already knows how to route `config.yaml -> custom_providers[]` entries into Hermes Agent. The missing piece was a WebUI settings flow that writes those entries.

## Current Implementation State

Implemented in `D:\ai\hermes\hermes-webui`.

Changed files:

- `api/providers.py`
  - Added `add_custom_provider(payload)`.
  - Validates provider name, base URL, model IDs, and API key shape.
  - Writes/updates a named `custom_providers[]` entry in active `config.yaml`.
  - Stores API key in active Hermes home `.env` using generated env var, e.g. `CUSTOM_ACME_CLOUD_API_KEY`.
  - Saves only `${CUSTOM_..._API_KEY}` reference in `config.yaml`, not raw key.
  - Invalidates model cache after save.

- `api/routes.py`
  - Added `POST /api/custom-providers`.
  - Calls `add_custom_provider`.

- `static/panels.js`
  - Added `_buildCustomProviderForm()`.
  - Settings -> Providers now renders an always-visible “Add custom cloud provider” card.
  - Fields: display name, base URL, model ID(s), API key.
  - Posts to `/api/custom-providers`.
  - Refreshes model dropdown/slash model caches after save.

- `static/style.css`
  - Added compact responsive layout for the custom provider form.

- `static/i18n.js`
  - Added English and zh-CN strings for the new form.
  - Other locales will fall back through existing `t()` behavior unless future work fills translations.

- `tests/test_custom_provider_add_ui.py`
  - New tests for config/env writing, replacing an existing provider with the same name, and frontend presence of the custom provider form.

- `CHANGELOG.md`
  - Added Unreleased note.

## Behavior Shape

Example form input:

- Name: `Acme Cloud`
- Base URL: `https://api.acme.example/v1`
- Model IDs: `acme-chat-pro, acme-chat-lite`
- API key: `sk-acme-test-key`

Expected saved `config.yaml` shape:

```yaml
custom_providers:
  - name: Acme Cloud
    base_url: https://api.acme.example/v1
    api_key: ${CUSTOM_ACME_CLOUD_API_KEY}
    api_mode: openai_compatible
    models:
      - acme-chat-pro
      - acme-chat-lite
```

Expected `.env` addition:

```env
CUSTOM_ACME_CLOUD_API_KEY=sk-acme-test-key
```

## Verification Already Run

Commands run from `D:\ai\hermes\hermes-webui`:

```powershell
$env:HERMES_HOME="$env:TEMP\hermes-webui-custom-provider-test"
$env:HERMES_WEBUI_PYTHON='D:\python\python.exe'
pytest tests/test_custom_provider_add_ui.py tests/test_custom_providers_in_panel.py -q
```

Result:

```text
15 passed in 1.39s
```

Syntax checks:

```powershell
D:\python\python.exe -m py_compile api\providers.py api\routes.py
node --check static\panels.js
```

Both passed with no output.

## Test Notes / Environment Gotchas

- Running plain `pytest` initially failed on Windows because `tests/conftest.py` tried to symlink real `~/.hermes/skills`, which needs elevated privileges on this machine.
- Running with isolated `HERMES_HOME` avoided that.
- Another run failed because the test server discovered WindowsApps `python3.EXE`; setting `HERMES_WEBUI_PYTHON='D:\python\python.exe'` fixed it.
- A broader custom-provider test group was started and appeared to hang; I stopped the pytest processes and then ran the narrower relevant suite successfully.

## Known Remaining Work

Recommended next AI steps:

1. Review the implementation for security edge cases.
   - The endpoint validates URL scheme/host but does not probe the endpoint.
   - It follows the same general pattern as existing custom provider config, but a reviewer may want stricter SSRF-style handling if a future “test connection” button is added.

2. Manual browser check.
   - Start WebUI with isolated state.
   - Open Settings -> Providers.
   - Confirm the new form renders cleanly at desktop and narrow widths.
   - Add a fake provider and confirm the model picker refreshes with the new provider group.

3. Consider whether API key should be optional.
   - Current implementation allows empty key and writes provider config without an `.env` reference.
   - This supports keyless/local-compatible endpoints, but the user asked for cloud vendors, so product decision may be to require a key in UI.

4. Consider edit/remove UX for custom providers.
   - Existing code marks custom providers as non-configurable/read-only cards.
   - This change adds create/replace by same name, but no explicit remove custom provider button.

5. Expand translations if desired.
   - Only English and zh-CN were added.

## Current Git Status

At handoff time:

```text
 M CHANGELOG.md
 M api/providers.py
 M api/routes.py
 M static/i18n.js
 M static/panels.js
 M static/style.css
?? tests/test_custom_provider_add_ui.py
?? CUSTOM_PROVIDER_HANDOFF.md
```

