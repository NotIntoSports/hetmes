"""Regression coverage for adding custom cloud providers from WebUI."""

import importlib


def test_add_custom_provider_writes_config_and_env(monkeypatch, tmp_path):
    import api.config as config
    import api.providers as providers

    config_path = tmp_path / "config.yaml"
    env_path = tmp_path / ".env"
    monkeypatch.setattr(config, "_get_config_path", lambda: config_path)
    monkeypatch.setattr(providers, "_get_hermes_home", lambda: tmp_path)

    result = providers.add_custom_provider(
        {
            "name": "Acme Cloud",
            "base_url": "https://api.acme.example/v1",
            "model": "acme-chat-pro",
            "api_key": "sk-acme-test-key",
        }
    )

    assert result["ok"] is True
    assert result["provider"] == "custom:acme-cloud"
    assert result["env_var"] == "CUSTOM_ACME_CLOUD_API_KEY"

    yaml = importlib.import_module("yaml")
    saved = yaml.safe_load(config_path.read_text(encoding="utf-8"))
    assert saved["custom_providers"] == [
        {
            "name": "Acme Cloud",
            "base_url": "https://api.acme.example/v1",
            "api_key": "${CUSTOM_ACME_CLOUD_API_KEY}",
            "api_mode": "openai_compatible",
            "model": "acme-chat-pro",
        }
    ]
    assert "CUSTOM_ACME_CLOUD_API_KEY=sk-acme-test-key" in env_path.read_text(encoding="utf-8")


def test_add_custom_provider_replaces_existing_name(monkeypatch, tmp_path):
    import api.config as config
    import api.providers as providers

    config_path = tmp_path / "config.yaml"
    config_path.write_text(
        "custom_providers:\n"
        "  - name: Acme Cloud\n"
        "    base_url: https://old.example/v1\n"
        "    model: old-model\n",
        encoding="utf-8",
    )
    monkeypatch.setattr(config, "_get_config_path", lambda: config_path)
    monkeypatch.setattr(providers, "_get_hermes_home", lambda: tmp_path)

    result = providers.add_custom_provider(
        {
            "name": "Acme Cloud",
            "base_url": "https://api.acme.example/v1",
            "models": ["acme-chat-pro", "acme-chat-lite"],
        }
    )

    assert result["ok"] is True
    yaml = importlib.import_module("yaml")
    saved = yaml.safe_load(config_path.read_text(encoding="utf-8"))
    assert len(saved["custom_providers"]) == 1
    assert saved["custom_providers"][0]["base_url"] == "https://api.acme.example/v1"
    assert saved["custom_providers"][0]["models"] == ["acme-chat-pro", "acme-chat-lite"]


def test_providers_panel_has_custom_provider_form():
    src = open("static/panels.js", encoding="utf-8").read()

    assert "_buildCustomProviderForm" in src
    assert "providers_custom_add_title" in src
    assert "/api/custom-providers" in src
    assert "_removeCustomProvider" in src
    assert "_prefillCustomProviderForm" in src
    assert "/api/custom-providers/delete" in src
    assert "data-custom-provider-delete" in src
    assert "_isCustomProviderWebuiManageable" in src


def test_add_custom_provider_rejects_invalid_base_url():
    import api.providers as providers

    for bad_url in ("file:///etc/passwd", "javascript:alert(1)", "ftp://example.com/v1", "not-a-url"):
        result = providers.add_custom_provider(
            {
                "name": "Bad Provider",
                "base_url": bad_url,
                "model": "test-model",
            }
        )
        assert result["ok"] is False, f"Expected rejection for {bad_url!r}"


def test_remove_custom_provider_deletes_config_and_env(monkeypatch, tmp_path):
    import api.config as config
    import api.providers as providers

    config_path = tmp_path / "config.yaml"
    env_path = tmp_path / ".env"
    env_path.write_text("CUSTOM_ACME_CLOUD_API_KEY=sk-acme-test-key\n", encoding="utf-8")
    config_path.write_text(
        "custom_providers:\n"
        "  - name: Acme Cloud\n"
        "    base_url: https://api.acme.example/v1\n"
        "    api_key: ${CUSTOM_ACME_CLOUD_API_KEY}\n"
        "    model: acme-chat-pro\n"
        "  - name: Other Cloud\n"
        "    base_url: https://other.example/v1\n"
        "    model: other-model\n",
        encoding="utf-8",
    )
    monkeypatch.setattr(config, "_get_config_path", lambda: config_path)
    monkeypatch.setattr(providers, "_get_hermes_home", lambda: tmp_path)

    result = providers.remove_custom_provider("custom:acme-cloud")

    assert result["ok"] is True
    assert result["action"] == "removed"
    yaml = importlib.import_module("yaml")
    saved = yaml.safe_load(config_path.read_text(encoding="utf-8"))
    assert len(saved["custom_providers"]) == 1
    assert saved["custom_providers"][0]["name"] == "Other Cloud"
    env_text = env_path.read_text(encoding="utf-8")
    assert "CUSTOM_ACME_CLOUD_API_KEY" not in env_text


def test_remove_custom_provider_unknown_id():
    import api.providers as providers

    result = providers.remove_custom_provider("custom:does-not-exist")
    assert result["ok"] is False
    assert "not found" in result["error"].lower()


def test_get_providers_includes_custom_base_url(monkeypatch, tmp_path):
    import api.config as config
    import api.providers as providers
    import api.profiles as profiles
    import sys
    import types

    fake_pkg = types.ModuleType("hermes_cli")
    fake_pkg.__path__ = []
    fake_models = types.ModuleType("hermes_cli.models")
    fake_models.list_available_providers = lambda: []
    fake_models.provider_model_ids = lambda pid: []
    fake_auth = types.ModuleType("hermes_cli.auth")
    fake_auth.get_auth_status = lambda _pid: {}
    monkeypatch.setitem(sys.modules, "hermes_cli", fake_pkg)
    monkeypatch.setitem(sys.modules, "hermes_cli.models", fake_models)
    monkeypatch.setitem(sys.modules, "hermes_cli.auth", fake_auth)
    monkeypatch.setattr(profiles, "get_active_hermes_home", lambda: tmp_path)

    old_cfg = dict(config.cfg)
    old_mtime = config._cfg_mtime
    config.cfg.clear()
    config.cfg["model"] = {"provider": "anthropic"}
    config.cfg["custom_providers"] = [
        {
            "name": "Acme Cloud",
            "base_url": "https://api.acme.example/v1",
            "model": "acme-chat-pro",
        }
    ]
    try:
        result = providers.get_providers()
        acme = [p for p in result["providers"] if p["id"] == "custom:acme-cloud"][0]
        assert acme["base_url"] == "https://api.acme.example/v1"
        assert acme.get("webui_editable") is True
    finally:
        config.cfg.clear()
        config.cfg.update(old_cfg)
        config._cfg_mtime = old_mtime
