# Upstream Context — DreamServer Architecture Relevant to PR #1057

## Host Agent Role

The host agent (`dream-server/bin/dream-host-agent.py`) is an HTTP service that mediates between the dashboard-api (running in a Docker container with read-only config mount) and the host's Docker daemon. Key responsibilities:

- Extension lifecycle: install, start, stop, activate/deactivate
- Model management: download, activate, verify SHA256 against library catalog
- Core service recreation: force-recreate approved core services
- Config sync: copy extension configs to INSTALL_DIR/config/ (dashboard-api can't write there)
- Compose flag resolution: cache `.compose-flags` from `resolve-compose-stack.sh`

## Docker Compose Stack Architecture

DreamServer uses a layered compose approach:
1. `docker-compose.base.yml` — core services (llama-server, open-webui, litellm, etc.)
2. GPU overlay (`docker-compose.nvidia.yml` or `docker-compose.amd.yml`)
3. Extension fragments (`-f extensions/services/<ext>/compose.yaml`)
4. User extensions (`-f user-extensions/<ext>/compose.yaml`)

The full flag set is resolved via `resolve_compose_flags()` which caches output of `resolve-compose-stack.sh` in `.compose-flags`.

## Cross-Extension Dependencies

Some extensions declare `depends_on` for other extensions:
- `perplexica/compose.yaml` → `depends_on: searxng`
- `openclaw/compose.yaml` → `depends_on: searxng`

This means you cannot safely pull perplexica without searxng being defined in the compose set, even though they're separate extensions.

## Model Library Catalog

`config/model-library.json` is the authoritative list of allowed models. The host agent validates download requests against this catalog to prevent arbitrary URL downloads. Missing/unreadable catalog previously conflated with policy denial (both 403).

## `_recreate_llama_server` Call Graph

Called from three paths:
1. **Model activation** (`_do_model_activate`, line ~2037): Primary path on Windows/WSL2 where `_in_container` is true
2. **Rollback** (`_do_model_activate`, line ~2151): On failed activation, roll back using saved env
3. **Bootstrap upgrade** (line ~2359): After updating .env during bootstrap

The function inspects the existing llama-server container and recreates it via `docker run` (not compose) because relative bind-mount paths resolve incorrectly when compose runs inside a container.

## AMD/ROCm Relevance

The host agent uses `GPU_BACKEND` env var ("nvidia", "amd", "apple") to select compose overlays. `_recreate_llama_server` handles GPU device requests generically from container inspection — no GPU-backend-specific code in the changed functions. However:
- The lemonade.yaml regeneration in `_do_model_activate` is AMD-specific
- `_precreate_data_dirs` changes could affect AMD extension data dirs if they use long-form volumes

## Key Constants

- `SERVICE_ID_RE = r"^[a-z0-9][a-z0-9_-]*$"` — validates service IDs
- `SUBPROCESS_TIMEOUT_START = 600` (10 min) for image pulls
- `MAX_BODY = 16384` (16 KB) for request bodies
- `_ALLOWED_CORE_RECREATE_IDS` — allowlist for dashboard-triggered recreation
