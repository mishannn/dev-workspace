
#!/usr/bin/env bash
set -Ee

INIT_DIR="${HOME}/init"

if [[ -d "$INIT_DIR" ]]; then
    echo "[init] Loading local configuration..."

    # C locale guarantees predictable alphabetical ordering.
    export LC_ALL=C

    for script in "$INIT_DIR"/*.sh; do
        [[ -f "$script" ]] || continue

        echo "[init] Running $(basename "$script")"
        source "$script"
    done

    echo "[init] Local configuration loaded"
else
    echo "[init] No local configuration found, skipping"
fi

exec "$@"
